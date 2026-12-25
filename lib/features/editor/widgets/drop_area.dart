import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../../services/file_drop.dart';
import '../notifier.dart';
import 'media_panel.dart';

/// 20261225 - Lets files be dropped anywhere on the editor.
class DropArea extends ConsumerStatefulWidget {
  /// 20261225 - Wraps the whole editor.
  const DropArea({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<DropArea> createState() => _DropAreaState();
}

class _DropAreaState extends ConsumerState<DropArea> {
  late final FileDrop _files = ref.read(fileDropProvider);

  /// 20261225 - Starts taking drops.
  @override
  void initState() {
    super.initState();
    _files.onDrop = _dropped;
  }

  /// 20261225 - Stops taking drops.
  @override
  void dispose() {
    _files.onDrop = null;
    super.dispose();
  }

  /// 20261225 - Adds the files, unless a question is already on screen.
  void _dropped(DroppedFiles files) {
    if (ModalRoute.of(context)?.isCurrent == false) return;
    ref
        .read(editorProvider.notifier)
        .addDropped(files, (count) => askSplit(context, count));
  }

  /// 20261225 - Covers the editor with a note while files are held over it.
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      ValueListenableBuilder(
        valueListenable: _files.hovering,
        builder: (context, hovering, note) =>
            hovering ? note! : const SizedBox.shrink(),
        child: Positioned.fill(
          child: IgnorePointer(
            child: Container(
              margin: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: panelColor.withValues(alpha: 0.92),
                border: Border.all(color: accent, width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.file_download_outlined, size: 48, color: accent),
                  SizedBox(height: 12),
                  Text('Drop to add', style: TextStyle(fontSize: 20)),
                  SizedBox(height: 6),
                  Text(
                    'Videos become clips. A sound file becomes the voiceover.',
                    style: TextStyle(color: faint),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
