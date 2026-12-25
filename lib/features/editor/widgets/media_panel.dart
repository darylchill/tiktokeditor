import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../project/notifier.dart';
import '../../project/state.dart';
import '../notifier.dart';
import 'panel.dart';

/// 20261224 - Asks whether [count] clips are one video or one each.
Future<bool?> askSplit(BuildContext context, int count) async {
  if (!context.mounted) return null;
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('You chose $count clips'),
      content: const Text(
        'Are they all for one video, or is each one a different video?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('One video from all'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('A project for each'),
        ),
      ],
    ),
  );
}

/// 20261224 - The clips and voiceover, and buttons to add or remove them.
class MediaPanel extends ConsumerWidget {
  /// 20261224 - Lists the files of the [project] on screen.
  const MediaPanel(this.project, {super.key});
  final ProjectState project;

  /// 20261224 - Locks every change while the project is busy.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(projectProvider(project.number).notifier);
    final editor = ref.read(editorProvider.notifier);
    final idle = project.busy == null;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Heading('Clips'),
        OutlinedButton.icon(
          onPressed: idle
              ? () => editor.pickClips((count) => askSplit(context, count))
              : null,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add clips'),
        ),
        if (project.edit.clips.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Or drop files anywhere on this page.',
              style: TextStyle(color: faint, fontSize: 12),
            ),
          ),
        const SizedBox(height: 8),
        for (final (i, clip) in project.edit.clips.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.memory(
                    clip.thumbs.first,
                    width: 36,
                    height: 56,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        clip.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${clip.duration.toStringAsFixed(1)}s',
                        style: const TextStyle(color: faint, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    SmallButton(
                      Icons.close,
                      'Remove clip',
                      idle ? () => actions.removeClip(i) : null,
                    ),
                    SmallButton(
                      Icons.playlist_add,
                      'Add to timeline',
                      idle ? () => actions.addToTimeline(i) : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        const Heading('Voiceover'),
        if (project.edit.voice case final voice?) ...[
          Row(
            children: [
              const Icon(Icons.mic, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${voice.name} (${voice.duration.toStringAsFixed(1)}s)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Remove voiceover',
                onPressed: idle ? actions.removeVoice : null,
                icon: const Icon(Icons.close, size: 16),
              ),
            ],
          ),
          if (voice.silenceCut >= 0.1)
            Text(
              'Voids shortened: ${voice.silenceCut.toStringAsFixed(1)}s of '
              'silence cut. Your file is unchanged.',
              style: const TextStyle(color: faint, fontSize: 12),
            ),
        ] else ...[
          OutlinedButton.icon(
            onPressed: idle ? () => editor.pickVoice() : null,
            icon: const Icon(Icons.mic_none, size: 18),
            label: const Text('Add voiceover'),
          ),
          const SizedBox(height: 6),
          const Text(
            'Optional. Without one, the clips keep their own sound.',
            style: TextStyle(color: faint, fontSize: 12),
          ),
        ],
      ],
    );
  }
}
