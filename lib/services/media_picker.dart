import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/project/models/media_item.dart';

/// 20261224 - Provides the file chooser. Set in main.dart.
final mediaPickerProvider = Provider<MediaPicker>(
  (ref) => throw UnimplementedError('Set mediaPickerProvider in main.dart'),
);

/// 20261224 - Lets the person choose clips or a voiceover.
abstract interface class MediaPicker {
  /// 20261224 - Opens the chooser and passes on the files, still unread. Not a
  /// Future, because a cancelled chooser never answers.
  void open({
    required bool asVoice,
    required void Function(List<MediaLoader>) onPicked,
  });
}
