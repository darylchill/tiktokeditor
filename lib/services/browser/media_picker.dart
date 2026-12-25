import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../features/project/models/media_item.dart';
import '../media_picker.dart';
import 'media_loader.dart';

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
    _onPicked?.call([
      for (final file in files) () => loadMedia(file, asVoice: asVoice),
    ]);
  }
}
