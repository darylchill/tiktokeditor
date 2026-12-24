import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../project/state.dart';
import 'panel.dart';

/// 20261224 - What to look at before posting. Takes no space when all is well.
class RuleChecks extends StatelessWidget {
  /// 20261224 - Reviews the [project] on screen.
  const RuleChecks(this.project, {super.key});
  final ProjectState project;

  /// 20261224 - Lists what stops a queue export first, then risks and notes.
  @override
  Widget build(BuildContext context) {
    final edit = project.edit;
    final gap = (edit.voice?.duration ?? 0) - edit.clipsLength;
    final items = [
      if (project.needsRecut)
        (
          Icons.content_cut,
          Colors.amber,
          'These cuts follow ${project.cutStyle!.id}. Press Start to cut them in the '
              '${project.style.id} style before exporting.',
        ),
      if (project.checkError case final e?)
        (Icons.error_outline, Colors.amber, e),
      for (final h in project.ruleHits)
        (
          h.blocked ? Icons.block : Icons.help_outline,
          h.blocked ? danger : Colors.amber,
          '"${h.found}": ${h.why}',
        ),
      if (edit.segments.isNotEmpty && gap > 0.3)
        (
          Icons.timer_outlined,
          Colors.amber,
          'The voice runs ${gap.toStringAsFixed(1)}s past the clips, so the '
              'last picture will freeze. Add or extend a clip.',
        ),
      for (final n in project.notes) (Icons.info_outline, faint, n),
    ];
    if (items.isEmpty) return const SizedBox();
    return Container(
      constraints: const BoxConstraints(maxHeight: 170),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: lineColor)),
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          const Heading('Check before posting'),
          for (final (icon, color, text) in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(text, style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
