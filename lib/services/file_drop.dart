import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/project/models/media_item.dart';

/// 20261225 - Provides files dropped on the page. Set in main.dart.
final fileDropProvider = Provider<FileDrop>(
  (ref) => throw UnimplementedError('Set fileDropProvider in main.dart'),
);

/// 20261225 - Files dropped together, sorted by kind and still unread.
class DroppedFiles {
  /// 20261225 - Groups the files. [others] holds the names of unusable ones.
  const DroppedFiles({
    this.clips = const [],
    this.voices = const [],
    this.others = const [],
  });
  final List<MediaLoader> clips;
  final List<MediaLoader> voices;
  final List<String> others;
}

/// 20261225 - Notices files dragged onto the page.
abstract interface class FileDrop {
  /// 20261225 - True while files are held over the page.
  ValueListenable<bool> get hovering;

  /// 20261225 - Called with each drop. Null ignores drops.
  set onDrop(void Function(DroppedFiles)? listener);
}
