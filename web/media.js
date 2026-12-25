// Reads clips and writes the final MP4 with Mediabunny. Everything stays in the browser.
import {
  ALL_FORMATS, AudioBufferSource, BlobSource, BufferTarget, CanvasSink, CanvasSource,
  Input, Mp4OutputFormat, Output, QUALITY_HIGH,
  getFirstEncodableAudioCodec, getFirstEncodableVideoCodec,
} from './vendor/mediabunny.min.mjs';

const LOUDNESS_STEP = 0.05;

function loudness(buffer) {
  const size = Math.round(buffer.sampleRate * LOUDNESS_STEP);
  const data = buffer.getChannelData(0);
  const out = [];
  for (let i = 0; i < data.length; i += size) {
    const end = Math.min(i + size, data.length);
    let sum = 0;
    for (let j = i; j < end; j++) sum += data[j] * data[j];
    out.push(Math.sqrt(sum / (end - i)));
  }
  return out;
}

async function decodeAudio(file) {
  const context = new OfflineAudioContext(2, 1, 48000);
  return context.decodeAudioData(await file.arrayBuffer());
}

// The sound of a clip measured on an earlier visit, or null when it has none. Fails only
// when the file itself is unreadable, which a small piece shows whatever its size.
async function readSound(file) {
  await file.slice(0, 1).arrayBuffer();
  try { return await decodeAudio(file); } catch { return null; }
}

async function inspectVoice(file) {
  let audio;
  try {
    audio = await decodeAudio(file);
  } catch {
    throw new Error(`${file.name} is not a sound file this browser can read.`);
  }
  return { duration: audio.duration, audio, loudness: loudness(audio) };
}

// Joins the kept parts of a recording. Tiny fades stop clicks at the joins.
function keepAudio(audio, starts, ends) {
  const rate = audio.sampleRate;
  const parts = starts.map((s, i) => [
    Math.round(s * rate), Math.min(audio.length, Math.round(ends[i] * rate)),
  ]);
  const joined = new AudioBuffer({
    numberOfChannels: audio.numberOfChannels, sampleRate: rate,
    length: parts.reduce((sum, [from, to]) => sum + to - from, 0),
  });
  const fade = Math.round(rate * 0.008);
  for (let c = 0; c < audio.numberOfChannels; c++) {
    const source = audio.getChannelData(c), out = joined.getChannelData(c);
    let at = 0;
    for (const [from, to] of parts) {
      const length = to - from;
      out.set(source.subarray(from, to), at);
      for (let i = 0; i < Math.min(fade, length); i++) {
        if (from > 0) out[at + i] *= i / fade;
        if (to < audio.length) out[at + length - 1 - i] *= i / fade;
      }
      at += length;
    }
  }
  return { duration: joined.duration, audio: joined, loudness: loudness(joined) };
}

// Plays part of a recording faster at its normal pitch. Short overlapping pieces are
// taken further apart than they are laid down, each nudged to line up with the last.
function speedAudio(audio, start, end, speed) {
  const rate = audio.sampleRate, channels = audio.numberOfChannels;
  const from = Math.min(audio.length, Math.round(start * rate));
  const size = Math.min(audio.length, Math.round(end * rate)) - from;
  const hop = Math.round(rate * 0.02), reach = Math.round(rate * 0.01), piece = hop * 2;
  const length = Math.max(1, Math.round(size / speed));
  const out = new AudioBuffer({ numberOfChannels: channels, sampleRate: rate, length });
  const inputs = Array.from({ length: channels }, (_, c) => audio.getChannelData(c).subarray(from, from + size));
  const outputs = Array.from({ length: channels }, (_, c) => out.getChannelData(c));
  const lead = inputs[0];
  let last = 0;
  for (let at = 0; at < length; at += hop) {
    let take = Math.round(at * speed);
    if (at > 0) {
      const wanted = last + hop, middle = take;
      let best = -Infinity;
      for (let t = Math.max(0, middle - reach); t <= middle + reach; t += 4) {
        let match = 0, power = 1e-9;
        for (let i = 0; i < hop; i += 4) {
          const x = lead[t + i] || 0;
          match += x * (lead[wanted + i] || 0);
          power += x * x;
        }
        const score = match / Math.sqrt(power);
        if (score > best) { best = score; take = t; }
      }
    }
    for (let c = 0; c < channels; c++) {
      for (let i = 0; i < piece && at + i < length; i++) {
        const fade = i < hop ? (at === 0 ? 1 : i / hop) : 2 - i / hop;
        outputs[c][at + i] += (inputs[c][take + i] || 0) * fade;
      }
    }
    last = take;
  }
  return out;
}

// Only Chrome, Edge, Brave and their relatives have userAgentData. Others often lack HEVC, the usual phone format.
const readableHint = () => navigator.userAgentData
  ? 'Convert it to H.264 (MP4), then add it again.'
  : 'Open the editor in Chrome, Edge or Brave.';

async function openVideo(file) {
  const input = new Input({ formats: ALL_FORMATS, source: new BlobSource(file) });
  const track = await input.getPrimaryVideoTrack();
  if (!track || !(await track.canDecode())) {
    const format = track?.codec?.toUpperCase();
    input.dispose();
    const problem = format ? `is ${format}, which` : 'uses a video format';
    throw new Error(`${file.name} ${problem} this browser cannot read. ${readableHint()}`);
  }
  return { input, track };
}

// A grid of small frames with their times, so the AI can "watch" the clip cheaply.
async function inspectClip(file) {
  let video;
  try {
    video = await openVideo(file);
  } catch (error) {
    throw error.message.includes(file.name)
      ? error : new Error(`${file.name} is not a video this browser can read.`);
  }
  try {
    const duration = await video.track.computeDuration();
    // About one frame a second for short clips, one every 2.5 seconds for long takes.
    const count = Math.min(48, Math.max(4, Math.min(16, Math.ceil(duration)), Math.ceil(duration / 2.5)));
    const times = Array.from({ length: count }, (_, i) => ((i + 0.5) * duration) / count);
    const w = 180, h = 320, columns = count > 16 ? 8 : 4;
    const sheet = document.createElement('canvas');
    sheet.width = w * columns;
    sheet.height = h * Math.ceil(count / columns);
    const g = sheet.getContext('2d');
    const thumb = document.createElement('canvas');
    thumb.width = 90;
    thumb.height = 160;
    const thumbs = [];
    const sink = new CanvasSink(video.track, { width: w, height: h, fit: 'cover', poolSize: 2 });
    let i = 0;
    for await (const frame of sink.canvasesAtTimestamps(times)) {
      const x = (i % columns) * w, y = Math.floor(i / columns) * h;
      if (frame) {
        g.drawImage(frame.canvas, x, y);
        thumb.getContext('2d').drawImage(frame.canvas, 0, 0, 90, 160);
      }
      thumbs.push(thumb.toDataURL('image/jpeg', 0.75).split(',')[1]);
      g.fillStyle = '#000';
      g.fillRect(x, y, 62, 28);
      g.fillStyle = '#ff0';
      g.font = 'bold 20px sans-serif';
      g.fillText(times[i].toFixed(1), x + 6, y + 21);
      i++;
    }
    let audio = null;
    if (await video.input.getPrimaryAudioTrack()) {
      try { audio = await decodeAudio(file); } catch { /* Treated as a silent clip. */ }
    }
    return {
      duration, audio,
      loudness: audio ? loudness(audio) : [],
      sheet: sheet.toDataURL('image/jpeg', 0.75).split(',')[1],
      thumbs,
    };
  } finally {
    video.input.dispose();
  }
}

// Used for both preview and export, so they sound the same.
function scheduleAudio(context, target, items, from, when) {
  const nodes = [];
  for (const { audio, at, offset, length } of items) {
    const skip = Math.max(0, from - at);
    if (skip >= length || offset + skip >= audio.duration) continue;
    const node = context.createBufferSource();
    node.buffer = audio;
    node.connect(target);
    node.start(when + Math.max(0, at - from), offset + skip, length - skip);
    nodes.push(node);
  }
  return nodes;
}

// overlay(context2d, seconds) draws the text; progress(0..1) returns false to cancel.
async function exportMp4({ segments, audio, duration, overlay, progress }) {
  const width = 1080, height = 1920, fps = 30;
  const videoCodec = await getFirstEncodableVideoCodec(['avc'], { width, height });
  const audioCodec = await getFirstEncodableAudioCodec(['aac']);
  if (!videoCodec || !audioCodec) {
    throw new Error('This browser cannot create an MP4. Use Chrome, Edge or Brave.');
  }
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const g = canvas.getContext('2d', { alpha: false });
  const output = new Output({
    format: new Mp4OutputFormat({ fastStart: 'in-memory' }), target: new BufferTarget(),
  });
  const video = new CanvasSource(canvas, { codec: videoCodec, quality: QUALITY_HIGH });
  const sound = new AudioBufferSource({ codec: audioCodec, bitrate: 192000 });
  output.addVideoTrack(video, { frameRate: fps });
  output.addAudioTrack(sound);

  const opened = new Map();
  try {
    const total = Math.max(1, Math.round(duration * fps));
    const mixer = new OfflineAudioContext(2, Math.ceil((total / fps) * 48000), 48000);
    scheduleAudio(mixer, mixer.destination, audio, 0, 0);
    const mixed = await mixer.startRendering();
    await output.start();

    const writeSound = async () => { await sound.add(mixed); sound.close(); };
    const writeVideo = async () => {
      let index = 0, begins = 0;
      const emit = async (frame) => {
        if (frame) g.drawImage(frame.canvas, 0, 0);
        return paint();
      };
      const still = document.createElement('canvas');
      still.width = width;
      still.height = height;
      const paint = async () => {
        overlay(g, index / fps);
        await video.add(index / fps, 1 / fps);
        index++;
        if (index % 5 === 0 && progress(index / total) === false) throw new Error('cancelled');
      };
      for (const [n, segment] of segments.entries()) {
        const ends = begins + (segment.end - segment.start) / segment.speed;
        const last = n === segments.length - 1;
        const times = [];
        for (let i = index; i < total && i / fps < ends - 1e-6; i++) {
          times.push(segment.start + (i / fps - begins) * segment.speed);
        }
        if (!opened.has(segment.file)) opened.set(segment.file, await openVideo(segment.file));
        const sink = new CanvasSink(opened.get(segment.file).track, {
          width, height, fit: 'cover', poolSize: 2,
        });
        for await (const frame of sink.canvasesAtTimestamps(times)) {
          if (frame && last) still.getContext('2d').drawImage(frame.canvas, 0, 0);
          await emit(frame);
        }
        begins = ends;
      }
      // The voice can outlast the clips: hold the final picture.
      while (index < total) await emit({ canvas: still });
      video.close();
    };
    await Promise.all([writeVideo(), writeSound()]);
    await output.finalize();
    return new Blob([output.target.buffer], { type: 'video/mp4' });
  } catch (error) {
    if (output.state !== 'finalized') await output.cancel().catch(() => {});
    throw error;
  } finally {
    for (const { input } of opened.values()) input.dispose();
  }
}

window.editorMedia = {
  inspectClip, inspectVoice, readSound, keepAudio, speedAudio, scheduleAudio, exportMp4,
};
