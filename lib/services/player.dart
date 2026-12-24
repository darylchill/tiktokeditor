import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/video_styles.dart';
import '../features/project/models/edit.dart';

/// 20261224 - Provides the preview player. Set in main.dart.
final playerProvider = Provider<Player>(
  (ref) => throw UnimplementedError('Set playerProvider in main.dart'),
);

/// 20261224 - Plays the project on screen.
///
/// Position changes on every frame, so it is a listenable for the few widgets
/// that draw it rather than feature state that would rebuild the screen.
abstract interface class Player {
  ValueListenable<double> get position;
  ValueListenable<bool> get playing;

  /// 20261224 - The picture itself.
  Widget get view;

  /// 20261224 - Shows [edit]. Another [project] starts from the beginning.
  void show(int project, Edit edit, VideoStyle style);

  /// 20261224 - Plays or pauses.
  void toggle();

  /// 20261224 - Stops sound and picture where they are.
  void pause();

  /// 20261224 - Jumps to [time] in seconds and keeps playing if it was.
  void seek(double time);
}
