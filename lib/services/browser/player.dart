import 'dart:js_interop';
import 'dart:math';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import '../../config/video_styles.dart';
import '../../features/project/models/edit.dart';
import '../../features/project/models/segment.dart';
import '../../features/project/timing/shots.dart';
import '../player.dart';
import 'media_js.dart';
import 'text_drawing.dart';

/// One video element, pointed at one shot.
class _Slot {
  final web.HTMLVideoElement video = web.HTMLVideoElement()
    ..muted = true
    ..playsInline = true
    ..preload = 'auto';
  Segment? shot;
  String url = '';

  bool get ready => shot != null && video.readyState >= 2 && !video.seeking;

  /// 20261224 - Gets the next shot ready to show without a gap.
  void cue(Segment next, String nextUrl, double at) {
    if (url != nextUrl) {
      url = nextUrl;
      video.src = nextUrl;
    }
    shot = next;
    // Loading a file resets the speed to the default one.
    video.defaultPlaybackRate = next.speed;
    video.playbackRate = next.speed;
    video.pause();
    video.currentTime = at;
  }
}

/// Plays the timeline on a canvas. The audio clock leads and video follows.
class BrowserPlayer implements Player {
  /// 20261224 - Makes the canvas and offers it to Flutter as [view].
  BrowserPlayer() {
    _canvas
      ..width = pictureWidth
      ..height = pictureHeight;
    _canvas.style
      ..width = '100%'
      ..height = '100%'
      ..pointerEvents = 'none';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (_) => _canvas);
    // Browsers stop drawing hidden tabs, so playback would lose sync.
    web.document.addEventListener(
      'visibilitychange',
      ((web.Event _) {
        if (web.document.hidden) pause();
      }).toJS,
    );
  }

  static const _viewType = 'editor-preview';

  @override
  final ValueNotifier<double> position = ValueNotifier(0);
  @override
  final ValueNotifier<bool> playing = ValueNotifier(false);
  @override
  Widget get view => const HtmlElementView(viewType: _viewType);

  int? _project;
  Edit _edit = Edit();
  VideoStyle _style = defaultStyle;
  final _canvas = web.HTMLCanvasElement();
  late final web.CanvasRenderingContext2D _g =
      _canvas.getContext('2d') as web.CanvasRenderingContext2D;
  web.AudioContext? _audio;
  List<web.AudioBufferSourceNode> _sounds = [];
  final _slots = [_Slot(), _Slot()];
  _Slot? _active;
  double _startedAt = 0;
  double _startedFrom = 0;
  bool _stalled = false;
  bool _frameAsked = false;

  /// 20261224 - Redraws for any change, and stops when the cut or voice is new,
  /// because the scheduled sound would no longer match.
  @override
  void show(int project, Edit edit, VideoStyle style) {
    final before = _edit;
    final switched = project != _project;
    _project = project;
    _edit = edit;
    _style = style;
    if (switched ||
        !identical(before.segments, edit.segments) ||
        !identical(before.voice, edit.voice)) {
      pause();
      for (final s in _slots) {
        s.shot = null;
      }
      position.value = switched ? 0 : min(position.value, edit.duration);
    }
    _askFrame();
  }

  /// 20261224 - Draws once, soon, however often it is asked.
  void _askFrame() {
    if (_frameAsked) return;
    _frameAsked = true;
    web.window.requestAnimationFrame(((JSNumber _) => _frame()).toJS);
  }

  /// 20261224 - Plays or pauses.
  @override
  void toggle() => playing.value ? pause() : play();

  /// 20261224 - Starts sound and picture from [position], or from the top at the end.
  void play() {
    if (_edit.duration == 0 || playing.value) return;
    if (position.value >= _edit.duration - 0.05) position.value = 0;
    final audio = _audio ??= web.AudioContext();
    audio.resume();
    _stalled = false;
    _startedFrom = position.value;
    _startedAt = audio.currentTime + 0.05;
    _sounds = editorMedia
        .scheduleAudio(
          audio,
          audio.destination,
          audioItems(_edit).toJS,
          _startedFrom,
          _startedAt,
        )
        .toDart;
    playing.value = true;
    _askFrame();
  }

  /// 20261224 - Stops sound and picture where they are.
  @override
  void pause() {
    if (!playing.value) return;
    playing.value = false;
    for (final s in _sounds) {
      s.stop();
      s.disconnect();
    }
    _sounds = [];
    for (final s in _slots) {
      s.video.pause();
    }
  }

  /// 20261224 - Jumps to [time] and carries on playing if it was.
  @override
  void seek(double time) {
    final resume = playing.value;
    pause();
    position.value = time.clamp(0, _edit.duration);
    for (final s in _slots) {
      s.shot = null;
    }
    resume ? play() : _askFrame();
  }

  /// 20261224 - Draws the current moment and keeps the video on the sound's clock.
  void _frame() {
    _frameAsked = false;
    final segments = _edit.segments;
    if (segments.isEmpty) {
      _g
        ..fillStyle = '#000'.toJS
        ..fillRect(0, 0, pictureWidth, pictureHeight);
      return;
    }
    if (playing.value && !_stalled) {
      final elapsed = max(0.0, _audio!.currentTime - _startedAt);
      position.value = min(_startedFrom + elapsed, _edit.duration);
      if (position.value >= _edit.duration) pause();
    }
    final time = position.value;
    final (index, begins) = shotAt(segments, time);
    final shot = segments[index];
    final target = min(shot.sourceAt(time - begins), shot.end - 0.02);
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

    if (playing.value) {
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
      final scale = max(
        pictureWidth / video.videoWidth,
        pictureHeight / video.videoHeight,
      );
      final w = video.videoWidth * scale, h = video.videoHeight * scale;
      _g.drawImage(
        video,
        (pictureWidth - w) / 2,
        (pictureHeight - h) / 2,
        w,
        h,
      );
      drawText(_g, time, _style, _edit.title, _edit.cuesFor(_style));
    }
    if (playing.value || !active.ready) _askFrame();
  }

  /// 20261224 - The address of the clip that a shot comes from.
  String _url(Segment s) => handleOf(_edit.clips[s.media]).url;
}
