import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/video_styles.dart';
import '../features/project/models/edit.dart';

/// 20261224 - Provides the MP4 export. Set in main.dart.
final videoExporterProvider = Provider<VideoExporter>(
  (ref) => throw UnimplementedError('Set videoExporterProvider in main.dart'),
);

/// 20261224 - The video was made, but not saved where it belongs.
class VideoSaveException implements Exception {
  /// 20261224 - Takes text that says where the video went instead.
  VideoSaveException(this.message);
  final String message;

  /// 20261224 - Shows the message alone.
  @override
  String toString() => message;
}

/// 20261224 - Makes an MP4 of an edit and saves it.
abstract interface class VideoExporter {
  /// 20261224 - Returns where the video was saved. [name] has no extension and
  /// gets a number if it is taken. [onProgress] gets 0 to 1 and
  /// answers false to cancel, which makes this throw.
  Future<String> export(
    Edit edit,
    VideoStyle style, {
    required String name,
    required bool Function(double) onProgress,
    required void Function() onSaving,
  });
}
