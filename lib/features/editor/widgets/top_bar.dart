import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../../config/version.dart';
import '../../../config/video_styles.dart';
import '../../ai/notifier.dart';
import '../../project/notifier.dart';
import '../../project/state.dart';
import '../notifier.dart';

/// 20261224 - Chooses the AI and skill, and starts or exports the project on screen.
class TopBar extends ConsumerWidget {
  /// 20261224 - Shows the bar for the [project] on screen.
  const TopBar(this.project, {super.key});
  final ProjectState project;

  /// 20261224 - Exports the project, after a warning when a rule may be broken.
  Future<void> _export(BuildContext context, EditorNotifier editor) async {
    final hits = project.ruleHits.where((h) => h.blocked).toList();
    if (hits.isNotEmpty || project.checkError != null) {
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            hits.isEmpty
                ? 'The rule check did not run'
                : 'This may break TikTok rules',
          ),
          content: Text(
            hits.isEmpty
                ? 'Your text has not been checked for risky claims.'
                : hits.map((h) => '"${h.found}": ${h.why}').join('\n\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Export anyway'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Go back'),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    await editor.export(project.number);
  }

  /// 20261224 - Keeps every action disabled while it would not work.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ai = ref.watch(aiProvider);
    final aiNotifier = ref.read(aiProvider.notifier);
    final editor = ref.watch(editorProvider);
    final editorNotifier = ref.read(editorProvider.notifier);
    final actions = ref.read(projectProvider(project.number).notifier);
    final option = ai.option;
    final exporting = project.busy?.startsWith('Exporting') ?? false;
    return Container(
      height: 56,
      color: panelColor,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const Icon(Icons.movie_edit, color: accent),
          const SizedBox(width: 8),
          if (MediaQuery.sizeOf(context).width > 820) ...[
            const Text(
              'tiktokeditor',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(width: 6),
            const Text(
              'v$appVersion',
              style: TextStyle(color: faint, fontSize: 11),
            ),
            const SizedBox(width: 18),
            const Text('Edit with', style: TextStyle(color: faint)),
            const SizedBox(width: 8),
          ],
          DropdownButton<String>(
            value: option?.id,
            hint: const Text('Connecting'),
            underline: const SizedBox(),
            onChanged: project.busy != null || editor.queue != null
                ? null
                : (id) => aiNotifier.choose(id!),
            items: [
              for (final p in ai.options)
                DropdownMenuItem(
                  value: p.id,
                  child: Text(p.ready ? p.label : '${p.label} (not ready)'),
                ),
            ],
          ),
          if (option != null && option.models.isNotEmpty) ...[
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: option.models.contains(ai.model) ? ai.model : null,
              hint: const Text('Model'),
              underline: const SizedBox(),
              onChanged: (m) => aiNotifier.setModel(m!),
              items: [
                for (final m in option.models)
                  DropdownMenuItem(value: m, child: Text(m)),
              ],
            ),
          ],
          if (option?.needsKey ?? false) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 190,
              child: TextField(
                obscureText: true,
                onChanged: aiNotifier.setApiKey,
                decoration: const InputDecoration(
                  hintText: 'API key (not saved)',
                ),
              ),
            ),
          ],
          IconButton(
            tooltip: 'Check for AIs again',
            onPressed: editorNotifier.loadAis,
            icon: const Icon(Icons.refresh, size: 18),
          ),
          const SizedBox(width: 8),
          if (MediaQuery.sizeOf(context).width > 820) ...[
            const Text('Skills', style: TextStyle(color: faint)),
            const SizedBox(width: 8),
          ],
          Tooltip(
            message: 'Whose video style to follow',
            child: DropdownButton<VideoStyle>(
              value: project.style,
              underline: const SizedBox(),
              onChanged: project.busy != null
                  ? null
                  : (s) => actions.chooseStyle(s!),
              items: [
                for (final s in videoStyles)
                  DropdownMenuItem(value: s, child: Text(s.id)),
              ],
            ),
          ),
          const Spacer(),
          if (project.busy != null)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          FilledButton.icon(
            onPressed: project.missing(ai) == null ? actions.start : null,
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: const Text('Start'),
          ),
          const SizedBox(width: 8),
          exporting
              ? OutlinedButton(
                  onPressed: editorNotifier.cancelExport,
                  child: const Text('Cancel'),
                )
              : OutlinedButton.icon(
                  onPressed:
                      project.busy == null &&
                          project.edit.duration > 0 &&
                          !editor.exporting
                      ? () => _export(context, editorNotifier)
                      : null,
                  icon: const Icon(Icons.file_download_outlined, size: 18),
                  label: const Text('Export'),
                ),
        ],
      ),
    );
  }
}
