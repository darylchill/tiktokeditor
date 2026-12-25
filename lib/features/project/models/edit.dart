import 'dart:math';

import '../../../config/video_styles.dart';
import '../timing/captions.dart';
import '../timing/shots.dart';
import '../timing/sound.dart';
import 'caption_cue.dart';
import 'media_item.dart';
import 'segment.dart';
import 'title_text.dart';

/// The title stays up for the opening seconds only.
const titleSeconds = 4.0;

/// 20261224 - Everything needed to play or export one video, except its style.
///
/// Immutable. Captions and loudness are worked out once per edit, so progress
/// messages and other project changes do not repeat that work.
class Edit {
  /// 20261224 - Creates an edit; with no arguments, an empty one.
  Edit({
    this.clips = const [],
    this.voice,
    this.segments = const [],
    this.title = const TitleText(),
    this.lines = const [],
  });

  final List<MediaItem> clips;
  final MediaItem? voice;
  final List<Segment> segments;
  final TitleText title;

  /// The spoken words, one sentence per line.
  final List<String> lines;

  late final double clipsLength = totalLength(segments);
  late final double duration = segments.isEmpty
      ? 0
      : max(clipsLength, voice?.duration ?? 0);

  /// How loud the timeline is, from the voiceover or the clips.
  late final List<double> loudness =
      voice?.loudness ??
      timelineLoudness(segments, [
        for (final c in clips) c.loudness,
      ], loudnessStep);

  /// Parts of the timeline with speech, from the voiceover or the clips.
  late final List<(double, double)> voiced = () {
    final ranges = voicedRanges(loudness, loudnessStep);
    return ranges.isEmpty && duration > 0 ? [(0.0, duration)] : ranges;
  }();

  /// Captions timed to the sound.
  late final List<CaptionCue> cues = buildCaptions(lines, voiced);

  late final List<CaptionCue> _labels = shotLabels(lines, segments);

  /// 20261225 - The captions as [style] shows them: timed to the sound, or one
  /// label over all the shots of its line.
  List<CaptionCue> cuesFor(VideoStyle style) =>
      style.colorLabels ? _labels : cues;

  /// 20261224 - Whether any clip has talking in it, not just room noise.
  bool get clipsHaveSpeech =>
      clips.any((c) => voicedRanges(c.loudness, loudnessStep).isNotEmpty);

  /// 20261224 - Copies the edit. Pass `() => null` to remove the [voice].
  Edit copyWith({
    List<MediaItem>? clips,
    MediaItem? Function()? voice,
    List<Segment>? segments,
    TitleText? title,
    List<String>? lines,
  }) => Edit(
    clips: clips ?? this.clips,
    voice: voice == null ? this.voice : voice(),
    segments: segments ?? this.segments,
    title: title ?? this.title,
    lines: lines ?? this.lines,
  );
}
