import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/project/models/media_item.dart';

/// 20261225 - Provides the place projects are kept between visits. Set in
/// main.dart.
final projectStorageProvider = Provider<ProjectStorage>(
  (ref) => throw UnimplementedError('Set projectStorageProvider in main.dart'),
);

/// 20261225 - There is no room left to save something.
class StorageFullException implements Exception {}

/// 20261225 - Keeps the open projects through a reload or a closed page. Media
/// is stored apart from the text, so typing never writes a video again.
///
/// Errors other than [StorageFullException] have text that is safe to show.
abstract interface class ProjectStorage {
  /// 20261225 - Takes hold of the storage and returns the text last given to
  /// [writeProjects], or null the first time. Throws when another window has it.
  /// [onClosed] is called when the browser closes the storage by itself, which
  /// it does before clearing it on a full disk. Nothing works until [reopen].
  Future<String?> open({required void Function() onClosed});

  /// 20261230 - Opens the storage again and returns the ids of the media that is
  /// still in it.
  Future<Set<int>> reopen();

  /// 20261225 - Replaces the saved text.
  Future<void> writeProjects(String text);

  /// 20261225 - Stores a clip or voiceover with its file, and returns its id.
  Future<int> addMedia(MediaItem item);

  /// 20261225 - Loads what [addMedia] stored. Throws when it is gone or
  /// unreadable.
  Future<MediaItem> readMedia(int id, {required bool asVoice});

  /// 20261225 - Deletes all media except [ids]. Answers true if any was deleted.
  Future<bool> keepOnlyMedia(Set<int> ids);
}
