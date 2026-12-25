import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import '../file_drop.dart';
import 'media_loader.dart';

/// 20261225 - Takes files dropped anywhere on the page.
class BrowserFileDrop implements FileDrop {
  /// 20261225 - Starts watching the page. A dropped file is always caught,
  /// because the browser would otherwise open it in place of the editor.
  BrowserFileDrop() {
    _on('dragenter', (event) {
      event.preventDefault();
      hovering.value = true;
    });
    _on('dragover', (event) => event.preventDefault());
    _on('dragleave', (event) {
      // Moving between parts of the page also fires this, with a target.
      if (event.relatedTarget == null) hovering.value = false;
    });
    _on('drop', (event) {
      event.preventDefault();
      hovering.value = false;
      _onDrop?.call(_sorted(event.dataTransfer!.files));
    });
  }

  void Function(DroppedFiles)? _onDrop;

  @override
  final ValueNotifier<bool> hovering = ValueNotifier(false);

  @override
  set onDrop(void Function(DroppedFiles)? listener) => _onDrop = listener;

  /// 20261225 - Listens for drags that carry files. Dragged text is left alone.
  void _on(String type, void Function(web.DragEvent) act) =>
      web.window.addEventListener(
        type,
        ((web.DragEvent event) {
          final types = event.dataTransfer?.types.toDart ?? const [];
          if (types.any((t) => t.toDart == 'Files')) act(event);
        }).toJS,
      );

  /// 20261225 - Sorts files by the type the browser gives them.
  DroppedFiles _sorted(web.FileList list) {
    final files = [for (var i = 0; i < list.length; i++) list.item(i)!];
    bool isClip(web.File f) => f.type.startsWith('video/');
    bool isVoice(web.File f) => f.type.startsWith('audio/');
    return DroppedFiles(
      clips: [
        for (final f in files.where(isClip)) () => loadMedia(f, asVoice: false),
      ],
      voices: [
        for (final f in files.where(isVoice)) () => loadMedia(f, asVoice: true),
      ],
      others: [
        for (final f in files)
          if (!isClip(f) && !isVoice(f)) f.name,
      ],
    );
  }
}
