import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../project/models/title_text.dart';
import '../../project/notifier.dart';
import '../../project/state.dart';
import 'panel.dart';
import 'rule_checks.dart';
import 'synced_field.dart';

/// 20261224 - The script and on-screen text, with the rule check below.
class ScriptPanel extends ConsumerWidget {
  /// 20261224 - Edits the [project] on screen. Key it by project, so fields never mix.
  const ScriptPanel(this.project, {super.key});
  final ProjectState project;

  /// 20261224 - Splits script and on-screen text into two tabs.
  @override
  Widget build(BuildContext context, WidgetRef ref) => DefaultTabController(
    length: 2,
    child: Column(
      children: [
        const TabBar(
          labelPadding: EdgeInsets.zero,
          tabs: [
            Tab(text: 'Script', height: 40),
            Tab(text: 'On-screen text', height: 40),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: SyncedField(
                  value: project.script,
                  hint:
                      'Paste your script here. Notes and timings are fine; '
                      'the AI picks out the spoken words.',
                  onChanged: ref
                      .read(projectProvider(project.number).notifier)
                      .setScript,
                  expands: true,
                ),
              ),
              _TextTab(project),
            ],
          ),
        ),
        RuleChecks(project),
      ],
    ),
  );
}

/// 20261224 - The opening title and captions, as fields.
class _TextTab extends ConsumerWidget {
  /// 20261224 - Edits the text of the [project] on screen.
  const _TextTab(this.project);
  final ProjectState project;

  /// 20261224 - Labels the third title line the way the chosen skill uses it.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(projectProvider(project.number).notifier);
    final t = project.edit.title;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Heading('Opening title'),
        SyncedField(
          value: t.brand,
          hint: 'Brand',
          onChanged: (v) => actions.setTitle(
            TitleText(brand: v, product: t.product, ingredients: t.ingredients),
          ),
        ),
        const SizedBox(height: 6),
        SyncedField(
          value: t.product,
          hint: 'Product',
          onChanged: (v) => actions.setTitle(
            TitleText(brand: t.brand, product: v, ingredients: t.ingredients),
          ),
        ),
        const SizedBox(height: 6),
        SyncedField(
          value: t.ingredients,
          hint: project.style.detailHint,
          onChanged: (v) => actions.setTitle(
            TitleText(brand: t.brand, product: t.product, ingredients: v),
          ),
        ),
        const SizedBox(height: 14),
        const Heading('Captions'),
        SyncedField(
          value: project.edit.lines.join('\n'),
          hint: 'The spoken words, one sentence per line',
          onChanged: actions.setLines,
          lines: 8,
        ),
      ],
    );
  }
}
