import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../../services/link_opener.dart';
import '../../ai/models/ai_option.dart';
import '../../ai/notifier.dart';
import '../notifier.dart';
import 'panel.dart';

/// 20261225 - How to get each AI, from its maker's own pages (checked 2026-12-25).
const _programs = {
  'claude': (
    name: 'Claude Code',
    needs: 'By Anthropic. Needs a paid Claude plan.',
    install: 'curl -fsSL https://claude.ai/install.sh | bash',
    guide: 'https://code.claude.com/docs/en/quickstart',
  ),
  'codex': (
    name: 'Codex',
    needs: 'By OpenAI. Use your ChatGPT account.',
    install: 'curl -fsSL https://chatgpt.com/codex/install.sh | sh',
    guide: 'https://learn.chatgpt.com/docs/codex/cli',
  ),
};

/// 20261225 - Helps someone without a ready AI to install one and sign in.
class AiSetup extends ConsumerWidget {
  /// 20261225 - Shown by the guide while the chosen AI cannot be used.
  const AiSetup({super.key});

  /// 20261225 - Offers Claude and Codex first, and Gemini as another way.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ai = ref.watch(aiProvider);
    final chosen = ai.option!;
    if (chosen.ready) {
      return Text(
        chosen.needsKey
            ? 'Paste your ${chosen.label} API key in the box at the top. It is '
                  'not saved. Or choose Claude or Codex there.'
            : '${ai.missing}, at the top.',
      );
    }
    if (!_programs.containsKey(chosen.id)) return Text(chosen.note);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'You need Claude or Codex; one is enough. Open Terminal (hold '
          'Command, press Space, type Terminal, press Return), then copy a '
          'command below, paste it there and press Return.',
        ),
        for (final option in ai.options)
          if (!option.ready && _programs.containsKey(option.id))
            _Program(option),
      ],
    );
  }
}

/// 20261225 - One AI, with only the command it needs next.
class _Program extends ConsumerWidget {
  /// 20261225 - Installs or signs in to [option].
  const _Program(this.option);
  final AiOption option;

  /// 20261225 - The command can be copied or selected.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = _programs[option.id]!;
    final command = option.signIn ?? program.install;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      decoration: BoxDecoration(
        border: Border.all(color: lineColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                program.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(program.needs, style: const TextStyle(color: faint)),
              TextButton(
                onPressed: () => ref.read(linkOpenerProvider)(program.guide),
                child: Text('${program.name} guide'),
              ),
            ],
          ),
          if (option.signIn != null)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text(
                'It is installed. Sign in, and finish in the page that opens:',
              ),
            ),
          Container(
            color: barColor,
            padding: const EdgeInsets.only(left: 10),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    command,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                SmallButton(Icons.copy, 'Copy', () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: command));
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Copied. Paste it in Terminal.'),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 20261225 - What to press after the setup. It stays in view under the guide,
/// so someone coming back from Terminal sees it.
class AiSetupBar extends ConsumerWidget {
  /// 20261225 - Goes with [AiSetup].
  const AiSetupBar({super.key});

  /// 20261225 - Makes the same check as the button at the top.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ai = ref.watch(aiProvider);
    return Container(
      width: double.infinity,
      color: barColor,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Finished?'),
          FilledButton.icon(
            onPressed: ref.read(editorProvider.notifier).loadAis,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Check again'),
          ),
          if (ai.optionId != 'gemini' &&
              ai.options.any((o) => o.id == 'gemini'))
            TextButton(
              onPressed: () => ref.read(aiProvider.notifier).choose('gemini'),
              child: const Text('Use a Gemini key instead'),
            ),
        ],
      ),
    );
  }
}
