import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../../config/video_styles.dart';
import '../../ai/notifier.dart';
import '../../project/notifier.dart';
import '../../project/state.dart';
import '../../styles/notifier.dart';
import '../notifier.dart';
import 'style_review.dart';
import 'synced_field.dart';

/// 20261225 - Where the person says what they want and sees the style that was
/// suggested for it.
class StyleBar extends ConsumerWidget {
  /// 20261225 - Asks about the [project] on screen. Key it by project.
  const StyleBar(this.project, {super.key});
  final ProjectState project;

  /// 20261225 - Shows the request with the example videos, and the style below.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(projectProvider(project.number).notifier);
    final idle = project.busy == null;
    final canSuggest = project.canSuggest(ref.watch(aiProvider));
    return Container(
      color: panelColor,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SyncedField(
                  key: const ValueKey('request'),
                  value: project.request,
                  enabled: idle,
                  hint: 'What video do you want? Example: color exchange gifts',
                  onChanged: actions.setRequest,
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: idle && project.examples.length < maxExamples
                    ? ref.read(editorProvider.notifier).pickExamples
                    : null,
                icon: const Icon(Icons.video_library_outlined, size: 18),
                label: const Text('Add example videos'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: canSuggest ? actions.suggestStyle : null,
                icon: const Icon(Icons.lightbulb_outline, size: 18),
                label: const Text('Suggest style'),
              ),
            ],
          ),
          if (project.examples.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final (i, e) in project.examples.indexed)
                    InputChip(
                      label: Text(e.name),
                      visualDensity: VisualDensity.compact,
                      deleteButtonTooltipMessage: 'Remove example',
                      onDeleted: idle ? () => actions.removeExample(i) : null,
                    ),
                ],
              ),
            ),
          _StyleLine(project),
        ],
      ),
    );
  }
}

/// 20261225 - One line with the style in use, or the new one to review.
class _StyleLine extends ConsumerWidget {
  /// 20261225 - Describes the style of the [project] on screen.
  const _StyleLine(this.project);
  final ProjectState project;

  /// 20261225 - Says which style, who picked it and why.
  String get _text {
    final reason = project.styleReason ?? '';
    if (project.draft case final draft?) {
      return 'New style drafted: ${draft['id']}. $reason';
    }
    return switch (project.styleSource) {
      StyleSource.none => 'Style: the AI suggests one when you press Start.',
      StyleSource.suggested => 'Suggested: ${project.style.id}. $reason',
      StyleSource.chosen => 'Style: ${project.style.id}, chosen by you.',
    };
  }

  /// 20261225 - Offers a review for a new style, and otherwise a way to change it.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(projectProvider(project.number).notifier);
    final idle = project.busy == null;
    final canLearn =
        project.examples.isNotEmpty &&
        project.canSuggest(ref.watch(aiProvider));
    return Row(
      children: [
        Flexible(
          child: Tooltip(
            message: _text,
            child: Text(
              _text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        if (project.draft case final draft?) ...[
          TextButton(
            onPressed: idle
                ? () => showDialog<void>(
                    context: context,
                    builder: (_) =>
                        StyleReview(draft: draft, onSave: actions.saveStyle),
                  )
                : null,
            child: const Text('Review'),
          ),
          TextButton(
            onPressed: idle ? actions.discardStyle : null,
            child: const Text('Discard'),
          ),
        ] else
          MenuAnchor(
            menuChildren: [
              for (final s in ref.watch(stylesProvider))
                MenuItemButton(
                  onPressed: () => actions.chooseStyle(s),
                  child: Tooltip(message: s.summary, child: Text(s.id)),
                ),
              const Divider(height: 8),
              MenuItemButton(
                onPressed: canLearn
                    ? () => actions.suggestStyle(learn: true)
                    : null,
                child: const Text('Learn a new one from the examples'),
              ),
            ],
            builder: (context, menu, _) => TextButton(
              onPressed: idle
                  ? () => menu.isOpen ? menu.close() : menu.open()
                  : null,
              child: const Text('Change'),
            ),
          ),
      ],
    );
  }
}
