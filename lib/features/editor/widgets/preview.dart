import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../../services/player.dart';
import '../../project/state.dart';
import 'guide.dart';

/// 20261224 - Minutes, seconds and tenths, such as 0:07.4.
String _clock(double seconds) {
  final s = seconds.floor();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}'
      '.${((seconds - s) * 10).floor()}';
}

/// 20261224 - The picture, with play and the time under it. Until there is a
/// cut, the guide takes its place.
class Preview extends ConsumerWidget {
  /// 20261224 - Previews the [project] on screen.
  const Preview(this.project, {super.key});
  final ProjectState project;

  /// 20261224 - Only the button and the clock follow playback, not the whole screen.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playerProvider);
    final edit = project.edit;
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Center(
                  child: AspectRatio(aspectRatio: 9 / 16, child: player.view),
                ),
              ),
              if (edit.segments.isEmpty) Guide(project),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ValueListenableBuilder(
                valueListenable: player.playing,
                builder: (context, playing, _) => IconButton(
                  tooltip: playing ? 'Pause' : 'Play',
                  onPressed: edit.duration > 0 && project.busy == null
                      ? player.toggle
                      : null,
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder(
                valueListenable: player.position,
                builder: (context, time, _) => Text(
                  '${_clock(time)} / ${_clock(edit.duration)}',
                  style: const TextStyle(color: faint, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
