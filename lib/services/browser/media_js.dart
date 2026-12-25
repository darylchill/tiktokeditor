/// The bridge to web/media.js, which reads, plays and exports media.
library;

import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../features/project/models/edit.dart';
import '../../features/project/models/media_item.dart';

/// 20261224 - What media.js measured in a file.
extension type Inspected(JSObject _) implements JSObject {
  external double get duration;
  external web.AudioBuffer? get audio;
  external JSArray<JSNumber> get loudness;
  external String get sheet;
  external JSArray<JSString> get thumbs;
}

/// 20261224 - One piece of sound and where it goes on the timeline.
extension type AudioItem._(JSObject _) implements JSObject {
  external factory AudioItem({
    web.AudioBuffer audio,
    double at,
    double offset,
    double length,
  });
}

/// 20261224 - One piece of a source clip to export.
extension type Shot._(JSObject _) implements JSObject {
  external factory Shot({
    web.File file,
    double start,
    double end,
    double speed,
  });
}

/// 20261224 - Everything media.js needs to build an MP4.
extension type ExportJob._(JSObject _) implements JSObject {
  external factory ExportJob({
    JSArray<Shot> segments,
    JSArray<AudioItem> audio,
    double duration,
    JSFunction overlay,
    JSFunction progress,
  });
}

/// 20261224 - The functions in web/media.js.
extension type EditorMedia(JSObject _) implements JSObject {
  external JSPromise<Inspected> inspectClip(web.File file);
  external JSPromise<Inspected> inspectVoice(web.File file);
  external JSPromise<web.AudioBuffer?> readSound(web.File file);
  external Inspected keepAudio(
    web.AudioBuffer audio,
    JSArray<JSNumber> starts,
    JSArray<JSNumber> ends,
  );
  external web.AudioBuffer speedAudio(
    web.AudioBuffer audio,
    double start,
    double end,
    double speed,
  );
  external JSArray<web.AudioBufferSourceNode> scheduleAudio(
    web.BaseAudioContext context,
    web.AudioNode target,
    JSArray<AudioItem> items,
    double from,
    double when,
  );
  external JSPromise<web.Blob> exportMp4(ExportJob job);
}

@JS('editorMedia')
external EditorMedia get editorMedia;

extension type _JsError(JSObject _) implements JSObject {
  external String? get message;
}

/// 20261224 - The readable part of an error thrown by JavaScript.
String jsMessage(Object error) {
  try {
    return _JsError(error as JSObject).message ?? '$error';
  } catch (_) {
    return '$error';
  }
}

/// 20261224 - The browser's own data for a loaded file, kept in [MediaItem.handle].
class MediaHandle {
  /// 20261224 - Gives the file an address that a video element can open.
  MediaHandle(this.file, this.audio) : url = web.URL.createObjectURL(file);
  final web.File file;
  final web.AudioBuffer? audio;
  final String url;
}

/// 20261224 - Reads back the handle that the browser's picker put in [item].
MediaHandle handleOf(MediaItem item) => item.handle as MediaHandle;

/// 20261225 - Sound already sped up, dropped once its shot changes or is gone.
final _fastSound = Expando<web.AudioBuffer>();

/// 20261224 - The sound of an edit: the voiceover, or each shot's own sound.
/// Preview and export both use this, so they always sound the same.
List<AudioItem> audioItems(Edit edit) {
  final voice = edit.voice;
  if (voice != null) {
    return [
      AudioItem(
        audio: handleOf(voice).audio!,
        at: 0,
        offset: 0,
        length: voice.duration,
      ),
    ];
  }
  final items = <AudioItem>[];
  var at = 0.0;
  for (final s in edit.segments) {
    final audio = handleOf(edit.clips[s.media]).audio;
    if (audio != null && s.speed != 1) {
      final fast = _fastSound[s] ??= editorMedia.speedAudio(
        audio,
        s.start,
        s.end,
        s.speed,
      );
      items.add(AudioItem(audio: fast, at: at, offset: 0, length: s.length));
    } else if (audio != null) {
      items.add(
        AudioItem(audio: audio, at: at, offset: s.start, length: s.length),
      );
    }
    at += s.length;
  }
  return items;
}
