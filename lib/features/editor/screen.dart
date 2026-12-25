import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../project/notifier.dart';
import 'notifier.dart';
import 'saving.dart';
import 'widgets/drop_area.dart';
import 'widgets/media_panel.dart';
import 'widgets/panel.dart';
import 'widgets/preview.dart';
import 'widgets/project_tabs.dart';
import 'widgets/script_panel.dart';
import 'widgets/status_line.dart';
import 'widgets/style_bar.dart';
import 'widgets/timeline.dart';
import 'widgets/top_bar.dart';

/// 20261224 - Lays out the project on screen and the tabs of the others.
class EditorScreen extends ConsumerWidget {
  /// 20261224 - Creates the editor screen.
  const EditorScreen({super.key});

  /// 20261224 - Passes the current project down to every panel.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saving = ref.watch(savingProvider);
    if (saving.restoring case final what?) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [const CircularProgressIndicator(), Text(what)],
          ),
        ),
      );
    }
    final number = ref.watch(editorProvider.select((e) => e.current));
    final project = ref.watch(projectProvider(number));
    // 20261224 - Text fields, scroll and zoom belong to one project.
    final key = ValueKey(number);
    return Scaffold(
      body: DropArea(
        child: Column(
          children: [
            TopBar(project),
            const ProjectTabs(),
            StyleBar(project, key: key),
            StatusLine(project),
            if (saving.problem case final problem?)
              ErrorBar(problem, ref.read(savingProvider.notifier).dismiss),
            if (project.error case final error?)
              ErrorBar(
                error,
                () => ref.read(projectProvider(number).notifier).setError(null),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: LayoutBuilder(
                  builder: (context, box) => Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: (box.maxWidth * 0.22).clamp(170, 260),
                        child: Panel(MediaPanel(project)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Panel(Preview(project))),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: (box.maxWidth * 0.28).clamp(210, 340),
                        child: Panel(ScriptPanel(project, key: key)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 236,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                child: Panel(Timeline(project, key: key)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
