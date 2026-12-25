import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../ai/notifier.dart';
import '../../project/state.dart';
import 'ai_setup.dart';

/// 20261225 - The steps to a first video, shown until the project has a cut.
/// The next step to do is explained, and finished ones are ticked.
class Guide extends ConsumerStatefulWidget {
  /// 20261225 - Follows the [project] on screen.
  const Guide(this.project, {super.key});
  final ProjectState project;

  @override
  ConsumerState<Guide> createState() => _GuideState();
}

class _GuideState extends ConsumerState<Guide> {
  final _scroll = ScrollController();

  /// 20261225 - Lets go of the scroll position.
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 20261225 - Scrolls with a visible bar, because the AI setup is taller than
  /// a small window.
  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    final ai = ref.watch(aiProvider);
    final steps = [
      (
        title: 'Get an AI ready',
        help: 'It picks the shots from still frames of your clips.',
        done: ai.missing == null,
      ),
      (
        title: 'Add your clips',
        help:
            'Press Add clips on the left, or drop the files on this page. '
            'A voiceover is optional.',
        done: project.edit.clips.isNotEmpty,
      ),
      (
        title: 'Add your script',
        help: 'Paste the words of the video in the box on the right.',
        done: project.script.trim().isNotEmpty,
      ),
      (
        title: 'Press Start',
        help:
            'It is at the top right. The AI chooses a style, the shots, the '
            'title and the captions. This can take a few minutes.',
        done: false,
      ),
      (
        title: 'Check and export',
        help:
            'Play it, change what you like, then press Export. The video is '
            'saved on this Mac.',
        done: false,
      ),
    ];
    final next = steps.indexWhere((s) => !s.done);
    // While the AIs are being looked up, nothing is wrong yet.
    final setup = next == 0 && ai.option != null;
    return ColoredBox(
      color: panelColor,
      child: Column(
        children: [
          Expanded(
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        const Text(
                          'How to make a video',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        for (final (i, step) in steps.indexed)
                          _Step(
                            number: i + 1,
                            title: step.title,
                            done: step.done,
                            help: i == next ? step.help : null,
                            more: i == 0 && setup ? const AiSetup() : null,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (setup) const AiSetupBar(),
        ],
      ),
    );
  }
}

/// 20261225 - One line of the guide, with its explanation when it is next.
class _Step extends StatelessWidget {
  /// 20261225 - [help] and [more] are only given for the next step.
  const _Step({
    required this.number,
    required this.title,
    required this.done,
    this.help,
    this.more,
  });
  final int number;
  final String title;
  final bool done;
  final String? help;
  final Widget? more;

  /// 20261225 - Dims the steps that are not next.
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (done)
        const Icon(Icons.check_circle, size: 22, color: accent)
      else
        CircleAvatar(
          radius: 11,
          backgroundColor: help == null ? lineColor : accent,
          foregroundColor: help == null ? faint : Colors.black,
          child: Text('$number', style: const TextStyle(fontSize: 12)),
        ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: help == null
                  ? const TextStyle(color: faint)
                  : const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (help case final help?) Text(help),
            ?more,
          ],
        ),
      ),
    ],
  );
}
