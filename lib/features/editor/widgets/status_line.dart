import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../ai/notifier.dart';
import '../../project/state.dart';

/// One line that always says what is happening or what to do next.
class StatusLine extends ConsumerWidget {
  /// 20261224 - Describes the [project] on screen.
  const StatusLine(this.project, {super.key});
  final ProjectState project;

  /// 20261224 - Says where frames and script will go before Start is pressed.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ai = ref.watch(aiProvider);
    final ready = project.saved != null
        ? 'Saved to ${project.saved}'
        : ai.optionId == 'ollama'
        ? 'Ready. Everything stays on this Mac.'
        : 'Ready. Start sends still frames, your request and the '
              'script to '
              '${ai.option?.label}.';
    return Container(
      width: double.infinity,
      color: barColor,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      child: Text(
        project.missing(ai) ?? ready,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: faint, fontSize: 12),
      ),
    );
  }
}

/// 20261224 - A problem, shown until the person dismisses it.
class ErrorBar extends StatelessWidget {
  /// 20261224 - Shows [message] with a dismiss button.
  const ErrorBar(this.message, this.onClose, {super.key});
  final String message;
  final VoidCallback onClose;

  /// 20261224 - Lets the text be selected, so it can be copied.
  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFF5B1A22),
    padding: const EdgeInsets.only(left: 14),
    child: Row(
      children: [
        Expanded(child: SelectableText(message, maxLines: 4, minLines: 1)),
        IconButton(
          tooltip: 'Dismiss',
          onPressed: onClose,
          icon: const Icon(Icons.close, size: 18),
        ),
      ],
    ),
  );
}
