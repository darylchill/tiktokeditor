/// Browser side: file picking, server calls, preview playback and export.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'controller.dart';
import 'plan.dart';
import 'styles.dart';

extension type _Inspected(JSObject _) implements JSObject {
  external double get duration;
  external web.AudioBuffer? get audio;
  external JSArray<JSNumber> get loudness;
  external String get sheet;
  external JSArray<JSString> get thumbs;
}

extension type _AudioItem._(JSObject _) implements JSObject {
  external factory _AudioItem({
    web.AudioBuffer audio,
    double at,
    double offset,
    double length,
  });
}

extension type _Shot._(JSObject _) implements JSObject {
  external factory _Shot({web.File file, double start, double end});
}

extension type _ExportJob._(JSObject _) implements JSObject {
  external factory _ExportJob({
    JSArray<_Shot> segments,
    JSArray<_AudioItem> audio,
    double duration,
    JSFunction overlay,
    JSFunction progress,
  });
}

extension type _Media(JSObject _) implements JSObject {
  external JSPromise<_Inspected> inspectClip(web.File file);
  external JSPromise<_Inspected> inspectVoice(web.File file);
  external _Inspected keepAudio(
    web.AudioBuffer audio,
    JSArray<JSNumber> starts,
    JSArray<JSNumber> ends,
  );
  external JSArray<web.AudioBufferSourceNode> scheduleAudio(
    web.BaseAudioContext context,
    web.AudioNode target,
    JSArray<_AudioItem> items,
    double from,
    double when,
  );
  external JSPromise<web.Blob> exportMp4(_ExportJob job);
}

@JS('editorMedia')
external _Media get _media;

extension type _JsError(JSObject _) implements JSObject {
  external String? get message;
}

String _message(Object error) {
  try {
    return _JsError(error as JSObject).message ?? '$error';
  } catch (_) {
    return '$error';
  }
}

class _Handle {
  _Handle(this.file, this.audio) : url = web.URL.createObjectURL(file);
  final web.File file;
  final web.AudioBuffer? audio;
  final String url;
}

Future<dynamic> callServer(String path, [Object? body]) => _send(
  path,
  body == null
      ? web.RequestInit()
      : _post('application/json', jsonEncode(body).toJS),
);

web.RequestInit _post(String type, web.BodyInit body) => web.RequestInit(
  method: 'POST',
  headers: {'content-type': type}.jsify()! as web.HeadersInit,
  body: body,
);

Future<dynamic> _send(String path, web.RequestInit options) async {
  final web.Response response;
  final String text;
  try {
    response = await web.window.fetch(path.toJS, options).toDart;
    text = (await response.text().toDart).toDart;
  } catch (_) {
    throw 'The local server is not answering. Run ./start.sh again.';
  }
  final dynamic value;
  try {
    value = jsonDecode(text);
  } on FormatException {
    throw 'The local server sent an unreadable answer.';
  }
  if (!response.ok) throw value is Map ? '${value['error']}' : 'Server error';
  return value;
}

/// Hidden file input that hands the chosen files to [controller].
class FilePicker {
  FilePicker(this.controller, {required this.asVoice})
    : _input = web.HTMLInputElement() {
    _input
      ..type = 'file'
      ..multiple = !asVoice
      ..accept = asVoice ? 'audio/*,video/mp4' : 'video/*'
      ..ariaLabel = asVoice ? 'Voiceover file' : 'Clip files'
      ..style.display = 'none';
    _input.onchange = ((web.Event _) => _picked()).toJS;
    web.document.body!.append(_input);
  }

  final EditorController controller;
  final bool asVoice;
  final web.HTMLInputElement _input;

  void open() => _input.click();

  void _picked() {
    final list = _input.files;
    if (list == null) return;
    final files = [for (var i = 0; i < list.length; i++) list.item(i)!];
    // Lets the same file be chosen again later.
    _input.value = '';
    controller.addMedia([
      for (final file in files) () => _load(file),
    ], asVoice: asVoice);
  }

  /// Shortens the voids once here, so captions, shots, preview and export all
  /// work from the same audio.
  _Inspected _tightened(_Inspected voice) {
    final loudness = [for (final v in voice.loudness.toDart) v.toDartDouble];
    final kept = withoutVoids(
      voicedRanges(loudness, loudnessStep),
      voice.duration,
    );
    return _media.keepAudio(
      voice.audio!,
      [for (final (start, _) in kept) start.toJS].toJS,
      [for (final (_, end) in kept) end.toJS].toJS,
    );
  }

  Future<MediaItem> _load(web.File file) async {
    try {
      var info =
          await (asVoice ? _media.inspectVoice(file) : _media.inspectClip(file))
              .toDart;
      final original = info.duration;
      if (asVoice) info = _tightened(info);
      return MediaItem(
        name: file.name,
        duration: info.duration,
        loudness: [for (final v in info.loudness.toDart) v.toDartDouble],
        handle: _Handle(file, info.audio),
        thumbs: [
          if (!asVoice)
            for (final t in info.thumbs.toDart) base64Decode(t.toDart),
        ],
        sheet: asVoice ? '' : info.sheet,
        silenceCut: original - info.duration,
      );
    } catch (e) {
      throw _message(e);
    }
  }
}

const _width = 1080, _height = 1920;
const _font = '"Avenir Next Condensed", Impact, "Arial Narrow", sans-serif';

/// The title stays up for the opening seconds only.
const titleSeconds = 4.0;

/// Draws the title and captions. Preview and export both use this.
void drawText(
  web.CanvasRenderingContext2D g,
  double time,
  VideoStyle style,
  TitleText title,
  List<CaptionCue> cues,
) {
  g
    ..textAlign = 'center'
    ..textBaseline = 'middle'
    ..lineJoin = 'round';

  double fit(String text, double size, double maxWidth, [int weight = 900]) {
    g.font = '$weight ${size}px $_font';
    final width = g.measureText(text).width;
    return width <= maxWidth ? size : size * maxWidth / width;
  }

  void outlined(String text, double x, double y, double size, double edge) {
    g
      ..font = '900 ${size}px $_font'
      ..lineWidth = size * edge
      ..strokeStyle = '#000'.toJS
      ..fillStyle = '#fff'.toJS
      ..strokeText(text, x, y)
      ..fillText(text, x, y);
  }

  if (time < titleSeconds && !title.isEmpty) {
    var y = _height * style.titleTop;
    final (brandSize, productSize, detailSize) = style.titleSizes;
    for (final (text, size) in [
      (title.brand, brandSize),
      (title.product, productSize),
      (title.ingredients, detailSize),
    ]) {
      if (text.isEmpty) continue;
      final upper = text.toUpperCase();
      var lines = [upper];
      var fitted = fit(upper, size, _width * 0.86);
      // Two lines read better than one small one.
      if (fitted < size * 0.75) {
        lines = splitInTwo(upper);
        fitted = lines.map((l) => fit(l, size, _width * 0.86)).reduce(min);
      }
      for (final line in lines) {
        outlined(line, _width / 2, y + fitted / 2, fitted, 0.12);
        y += fitted * 1.12;
      }
    }
  }

  CaptionCue? cue;
  for (final (i, c) in cues.indexed) {
    final next = i + 1 < cues.length ? cues[i + 1].start : double.infinity;
    if (time >= c.start && time < min(c.end + 0.4, next)) cue = c;
  }
  if (cue == null) return;
  final words = [for (final w in cue.words) w.text.toUpperCase()];
  final size = fit(
    words.join('  '),
    style.captionSize,
    _width * style.captionWidth,
  );
  g.font = '900 ${size}px $_font';
  final gap = size * 0.3;
  final widths = [for (final w in words) g.measureText(w).width];
  final total = widths.fold(0.0, (a, b) => a + b) + gap * (words.length - 1);
  var x = (_width - total) / 2;
  final y = _height * style.captionHeight;
  final current = cue.words.lastIndexWhere((w) => w.start <= time);
  for (var i = 0; i < words.length; i++) {
    if (i == current) {
      g
        ..fillStyle = '#e3132b'.toJS
        ..beginPath()
        ..roundRect(
          x - gap * 0.45,
          y - size * 0.6,
          widths[i] + gap * 0.9,
          size * 1.2,
          (size * 0.18).toJS,
        )
        ..fill();
    }
    outlined(words[i], x + widths[i] / 2, y, size, 0.14);
    x += widths[i] + gap;
  }
}

/// One video element, pointed at one shot.
class _Slot {
  final web.HTMLVideoElement video = web.HTMLVideoElement()
    ..muted = true
    ..playsInline = true
    ..preload = 'auto';
  Segment? shot;
  String url = '';

  bool get ready => shot != null && video.readyState >= 2 && !video.seeking;

  void cue(Segment next, String nextUrl, double at) {
    if (url != nextUrl) {
      url = nextUrl;
      video.src = nextUrl;
    }
    shot = next;
    video.pause();
    video.currentTime = at;
  }
}

/// Plays the timeline on a canvas. The audio clock leads and video follows.
class Player extends ChangeNotifier {
  Player(this.controller) {
    canvas
      ..width = _width
      ..height = _height;
    canvas.style
      ..width = '100%'
      ..height = '100%'
      ..pointerEvents = 'none';
    ui_web.platformViewRegistry.registerViewFactory(viewType, (_) => canvas);
    controller.addListener(_timelineChanged);
    // Browsers stop drawing hidden tabs, so playback would lose sync.
    web.document.addEventListener(
      'visibilitychange',
      ((web.Event _) {
        if (web.document.hidden) pause();
      }).toJS,
    );
  }

  static const viewType = 'editor-preview';

  final EditorController controller;
  final canvas = web.HTMLCanvasElement();
  final position = ValueNotifier<double>(0);
  bool playing = false;

  late final web.CanvasRenderingContext2D _g =
      canvas.getContext('2d') as web.CanvasRenderingContext2D;
  web.AudioContext? _audio;
  List<web.AudioBufferSourceNode> _sounds = [];
  final _slots = [_Slot(), _Slot()];
  _Slot? _active;
  double _startedAt = 0;
  double _startedFrom = 0;
  bool _stalled = false;
  bool _frameAsked = false;
  List<Segment>? _lastSegments;
  MediaItem? _lastVoice;

  void _timelineChanged() {
    final cut =
        !identical(_lastSegments, controller.segments) ||
        !identical(_lastVoice, controller.voice);
    if (cut) {
      _lastSegments = controller.segments;
      _lastVoice = controller.voice;
      pause();
      for (final s in _slots) {
        s.shot = null;
      }
      position.value = min(position.value, controller.duration);
    }
    _askFrame();
  }

  void _askFrame() {
    if (_frameAsked) return;
    _frameAsked = true;
    web.window.requestAnimationFrame(((JSNumber _) => _frame()).toJS);
  }

  void toggle() => playing ? pause() : play();

  void play() {
    if (controller.duration == 0 || playing) return;
    if (position.value >= controller.duration - 0.05) position.value = 0;
    final audio = _audio ??= web.AudioContext();
    audio.resume();
    _stalled = false;
    _startedFrom = position.value;
    _startedAt = audio.currentTime + 0.05;
    _sounds = _media
        .scheduleAudio(
          audio,
          audio.destination,
          _audioItems().toJS,
          _startedFrom,
          _startedAt,
        )
        .toDart;
    playing = true;
    notifyListeners();
    _askFrame();
  }

  void pause() {
    if (!playing) return;
    playing = false;
    for (final s in _sounds) {
      s.stop();
      s.disconnect();
    }
    _sounds = [];
    for (final s in _slots) {
      s.video.pause();
    }
    notifyListeners();
  }

  void seek(double time) {
    final resume = playing;
    pause();
    position.value = time.clamp(0, controller.duration);
    for (final s in _slots) {
      s.shot = null;
    }
    resume ? play() : _askFrame();
  }

  List<_AudioItem> _audioItems() {
    final voice = controller.voice;
    if (voice != null) {
      return [
        _AudioItem(
          audio: (voice.handle as _Handle).audio!,
          at: 0,
          offset: 0,
          length: voice.duration,
        ),
      ];
    }
    final items = <_AudioItem>[];
    var at = 0.0;
    for (final s in controller.segments) {
      final audio = (controller.clips[s.media].handle as _Handle).audio;
      if (audio != null) {
        items.add(
          _AudioItem(audio: audio, at: at, offset: s.start, length: s.length),
        );
      }
      at += s.length;
    }
    return items;
  }

  void _frame() {
    _frameAsked = false;
    final segments = controller.segments;
    if (segments.isEmpty) {
      _g
        ..fillStyle = '#000'.toJS
        ..fillRect(0, 0, _width, _height);
      return;
    }
    if (playing && !_stalled) {
      final elapsed = max(0.0, _audio!.currentTime - _startedAt);
      position.value = min(_startedFrom + elapsed, controller.duration);
      if (position.value >= controller.duration) pause();
    }
    final time = position.value;
    final (index, begins) = shotAt(segments, time);
    final shot = segments[index];
    final target = min(shot.start + time - begins, shot.end - 0.02);
    final holding = time >= begins + shot.length;

    var active = _slots.where((s) => identical(s.shot, shot)).firstOrNull;
    if (active == null) {
      active = _slots.firstWhere((s) => s != _active);
      active.cue(shot, _url(shot), target);
    }
    if (_active != active) {
      _active?.video.pause();
      _active = active;
    }

    if (playing) {
      if (!active.ready && !_stalled) {
        // Freeze sound too, so a slow clip never drifts out of sync.
        _stalled = true;
        _audio!.suspend();
      } else if (active.ready && _stalled) {
        _stalled = false;
        _audio!.resume();
      }
      final video = active.video;
      if (active.ready && holding) {
        video.pause();
      } else if (active.ready) {
        if (video.paused) video.play().toDart.ignore();
        if ((video.currentTime - target).abs() > 0.3) {
          video.currentTime = target;
        }
      }
      if (index + 1 < segments.length) {
        final next = segments[index + 1];
        final spare = _slots.firstWhere((s) => s != active);
        if (!identical(spare.shot, next)) {
          spare.cue(next, _url(next), next.start);
        }
      }
    }

    if (active.ready) {
      final video = active.video;
      final scale = max(_width / video.videoWidth, _height / video.videoHeight);
      final w = video.videoWidth * scale, h = video.videoHeight * scale;
      _g.drawImage(video, (_width - w) / 2, (_height - h) / 2, w, h);
      drawText(_g, time, controller.style, controller.title, controller.cues);
    }
    if (playing || !active.ready) _askFrame();
  }

  String _url(Segment s) => (controller.clips[s.media].handle as _Handle).url;

  bool _cancelExport = false;
  void cancelExport() => _cancelExport = true;

  /// Builds the MP4 and saves it in the chosen skill's folder.
  Future<void> export() async {
    if (controller.busy != null || controller.duration == 0) return;
    pause();
    _cancelExport = false;
    // Fixed copies, so edits made during export cannot mix in.
    final style = controller.style;
    final title = controller.title, cues = controller.cues;
    controller
      ..setError(null)
      ..setBusy('Exporting 0%');
    try {
      final blob = await _media
          .exportMp4(
            _ExportJob(
              segments: [
                for (final s in controller.segments)
                  _Shot(
                    file: (controller.clips[s.media].handle as _Handle).file,
                    start: s.start,
                    end: s.end,
                  ),
              ].toJS,
              audio: _audioItems().toJS,
              duration: controller.duration,
              overlay: ((web.CanvasRenderingContext2D g, double t) {
                drawText(g, t, style, title, cues);
              }).toJS,
              progress: ((double value) {
                controller.setBusy('Exporting ${(value * 100).round()}%');
                return !_cancelExport;
              }).toJS,
            ),
          )
          .toDart;
      final name = _fileName(title);
      controller.setBusy('Exporting: saving the file');
      try {
        final reply = await _send(
          '/api/export?style=${style.id}&name=$name',
          _post('video/mp4', blob),
        );
        controller
          ..setBusy(null)
          ..setSaved('${(reply as Map)['saved']}');
      } catch (e) {
        // The video is finished, so hand it over rather than lose it.
        _download(blob, '$name.mp4');
        controller.setError(
          '${_message(e)} The video went to your Downloads folder instead.',
        );
      }
    } catch (e) {
      if (!_cancelExport) {
        controller.setError('Export failed: ${_message(e)}');
      }
    }
    controller.setBusy(null);
  }

  void _download(web.Blob blob, String name) {
    final url = web.URL.createObjectURL(blob);
    web.HTMLAnchorElement()
      ..href = url
      ..download = name
      ..click();
    Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  }

  String _fileName(TitleText title) {
    final name = '${title.brand} ${title.product}'
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (name.isEmpty) return 'tiktok-edit';
    return name.length > 60 ? name.substring(0, 60) : name;
  }
}
