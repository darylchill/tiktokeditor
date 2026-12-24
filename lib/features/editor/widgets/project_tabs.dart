import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../ai/notifier.dart';
import '../../project/notifier.dart';
import '../../project/state.dart';
import '../notifier.dart';
import 'panel.dart';

/// The open projects, and the queue that works through all of them.
class ProjectTabs extends ConsumerWidget {
  /// 20261224 - Creates the row of tabs.
  const ProjectTabs({super.key});

  /// 20261224 - Asks first when closing would throw work away.
  Future<void> _close(
    BuildContext context,
    EditorNotifier editor,
    ProjectState project,
  ) async {
    if (project.hasWork) {
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Close ${project.name}?'),
          content: const Text(
            'Its clips, script and edit will be removed from the editor. '
            'Your files and exported videos stay.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Close project'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep it'),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    editor.close(project.number);
  }

  /// 20261224 - Counts what each queue would take, so its button says so.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ai = ref.watch(aiProvider);
    final editor = ref.watch(editorProvider);
    final actions = ref.read(editorProvider.notifier);
    final projects = [
      for (final p in editor.projects) ref.watch(projectProvider(p)),
    ];
    final toEdit = projects.where((p) => p.canEdit(ai)).length;
    final toExport = projects.where((p) => p.canExport).length;
    return Container(
      height: 40,
      color: barColor,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final p in projects)
                  _ProjectTab(
                    p,
                    status: p.status(ai),
                    missing: p.missing(ai),
                    current: p.number == editor.current,
                    onShow: () => actions.show(p.number),
                    onClose: p.busy == null
                        ? () => _close(context, actions, p)
                        : null,
                  ),
                IconButton(
                  tooltip: 'New project',
                  onPressed: actions.add,
                  icon: const Icon(Icons.add, size: 18),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (editor.queue case final queue?)
            TextButton.icon(
              onPressed: editor.stopping ? null : actions.stopQueue,
              icon: const Icon(Icons.stop, size: 18),
              label: Text(editor.stopping ? 'Stopping' : '$queue all: stop'),
            )
          else ...[
            Tooltip(
              message: 'Start every project that is ready and not edited yet',
              child: TextButton.icon(
                onPressed: toEdit > 0 ? actions.editAll : null,
                icon: const Icon(Icons.auto_awesome, size: 16),
                label: Text('Start all ($toEdit)'),
              ),
            ),
            Tooltip(
              message: 'Export every finished edit without blocked claims',
              child: TextButton.icon(
                onPressed: toExport > 0 && !editor.exporting
                    ? actions.exportAll
                    : null,
                icon: const Icon(Icons.file_download_outlined, size: 16),
                label: Text('Export all ($toExport)'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 20261224 - One tab: its name, where the project stands, and a close button.
class _ProjectTab extends StatelessWidget {
  /// 20261224 - Without [onClose] the tab cannot be closed, such as while working.
  const _ProjectTab(
    this.project, {
    required this.status,
    required this.missing,
    required this.current,
    required this.onShow,
    required this.onClose,
  });

  final ProjectState project;
  final ProjectStatus status;

  /// What the project still needs before Start, or null.
  final String? missing;
  final bool current;
  final VoidCallback onShow;
  final VoidCallback? onClose;

  /// 20261224 - Explains the status icon in its tooltip.
  @override
  Widget build(BuildContext context) {
    final (icon, color, tip) = switch (status) {
      ProjectStatus.empty => (Icons.circle_outlined, faint, missing ?? ''),
      ProjectStatus.ready => (Icons.circle, faint, 'Ready to start'),
      ProjectStatus.working => (
        Icons.hourglass_top,
        accent,
        project.busy ?? '',
      ),
      ProjectStatus.failed => (
        Icons.error_outline,
        danger,
        'Something went wrong. Open it to see what.',
      ),
      ProjectStatus.review => (
        Icons.warning_amber,
        Colors.amber,
        'Needs your check, so Export all skips it',
      ),
      ProjectStatus.edited => (Icons.movie_outlined, accent, 'Edited'),
      ProjectStatus.saved => (Icons.check_circle, accent, 'Exported'),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 4, right: 4),
      child: Material(
        color: current ? panelColor : Colors.transparent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onShow,
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Row(
              children: [
                Tooltip(
                  message: tip,
                  child: Icon(icon, size: 14, color: color, semanticLabel: tip),
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 170),
                  child: Text(
                    project.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: current ? null : faint,
                    ),
                  ),
                ),
                SmallButton(Icons.close, 'Close project', onClose),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
