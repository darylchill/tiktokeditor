import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../features/project/models/media_item.dart';
import '../../features/project/timing/sound.dart';
import '../media_picker.dart';
import 'media_js.dart';

/// 20261224 - Chooses files with two hidden inputs, one per kind.
class BrowserMediaPicker implements MediaPicker {
  final _clips = _FileInput(asVoice: false);
  final _voice = _FileInput(asVoice: true);

  /// 20261224 - Opens the matching input.
  @override
  void open({
    required bool asVoice,
    required void Function(List<MediaLoader>) onPicked,
  }) => (asVoice ? _voice : _clips).open(onPicked);
}

/// 20261224 - One hidden file input, and how its files are read.
class _FileInput {
  /// 20261224 - Adds the input to the page.
  _FileInput({required this.asVoice}) : _input = web.HTMLInputElement() {
    _input
      ..type = 'file'
      ..multiple = !asVoice
      ..accept = asVoice ? 'audio/*,video/mp4' : 'video/*'
      ..ariaLabel = asVoice ? 'Voiceover file' : 'Clip files'
      ..style.display = 'none';
    _input.onchange = ((web.Event _) => _picked()).toJS;
    web.document.body!.append(_input);
  }

  final bool asVoice;
  final web.HTMLInputElement _input;
  void Function(List<MediaLoader>)? _onPicked;

  /// 20261224 - Opens the browser's file chooser.
  void open(void Function(List<MediaLoader>) onPicked) {
    _onPicked = onPicked;
    _input.click();
  }

  /// 20261224 - Passes on the chosen files without reading them yet.
  void _picked() {
    final list = _input.files;
    if (list == null) return;
    final files = [for (var i = 0; i < list.length; i++) list.item(i)!];
    // Lets the same file be chosen again later.
    _input.value = '';
    _onPicked?.call([for (final file in files) () => _load(file)]);
  }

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
  Future<MediaItem> _load(web.File file) async {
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
}
