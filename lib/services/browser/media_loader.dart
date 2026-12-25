import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../features/project/models/media_item.dart';
import '../../features/project/timing/sound.dart';
import 'media_js.dart';

/// Shortens the voids once here, so captions, shots, preview and export all
/// work from the same audio.
Inspected _tightened(Inspected voice) {
  final loudness = [for (final v in voice.loudness.toDart) v.toDartDouble];
  final kept = withoutVoids(
    voicedRanges(loudness, loudnessStep),
    voice.duration,
  );
  return editorMedia.keepAudio(
    voice.audio!,
    [for (final (start, _) in kept) start.toJS].toJS,
    [for (final (_, end) in kept) end.toJS].toJS,
  );
}

/// 20261224 - Measures one file. Throws text that is safe to show.
Future<MediaItem> loadMedia(web.File file, {required bool asVoice}) async {
  try {
    var info =
        await (asVoice
                ? editorMedia.inspectVoice(file)
                : editorMedia.inspectClip(file))
            .toDart;
    final original = info.duration;
    if (asVoice) info = _tightened(info);
    return MediaItem(
      name: file.name,
      duration: info.duration,
      loudness: [for (final v in info.loudness.toDart) v.toDartDouble],
      handle: MediaHandle(file, info.audio),
      thumbs: [
        if (!asVoice)
          for (final t in info.thumbs.toDart) base64Decode(t.toDart),
      ],
      sheet: asVoice ? '' : info.sheet,
      silenceCut: original - info.duration,
    );
  } catch (e) {
    throw jsMessage(e);
  }
}
