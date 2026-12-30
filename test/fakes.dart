import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:tiktokeditor/config/video_styles.dart';
import 'package:tiktokeditor/features/project/models/edit.dart';
import 'package:tiktokeditor/features/project/models/media_item.dart';
import 'package:tiktokeditor/services/file_drop.dart';
import 'package:tiktokeditor/services/media_picker.dart';
import 'package:tiktokeditor/services/player.dart';
import 'package:tiktokeditor/services/project_storage.dart';
import 'package:tiktokeditor/services/video_exporter.dart';

/// 20261224 - Records what the player was asked to show.
class FakePlayer implements Player {
  final shown = <(int, Edit, VideoStyle)>[];
  int pauses = 0;

  @override
  final ValueNotifier<double> position = ValueNotifier(0);
  @override
  final ValueNotifier<bool> playing = ValueNotifier(false);
  @override
  Widget get view => const SizedBox();
  @override
  void show(int project, Edit edit, VideoStyle style) =>
      shown.add((project, edit, style));
  @override
  void toggle() => playing.value = !playing.value;
  @override
  void pause() => pauses++;
  @override
  void seek(double time) => position.value = time;
}

/// 20261224 - Lets a test choose files whenever it wants.
class FakePicker implements MediaPicker {
  late void Function(List<MediaLoader>) pick;

  @override
  void open({
    required bool asVoice,
    required void Function(List<MediaLoader>) onPicked,
  }) => pick = onPicked;
}

/// 20261225 - Lets a test hold and drop files.
class FakeFileDrop implements FileDrop {
  void Function(DroppedFiles)? drop;

  @override
  final ValueNotifier<bool> hovering = ValueNotifier(false);
  @override
  set onDrop(void Function(DroppedFiles)? listener) => drop = listener;
}

/// 20261224 - Pretends to export, and can wait, fail or be cancelled.
class FakeExporter implements VideoExporter {
  final exported = <Edit>[];
  final names = <String>[];
  Completer<void>? hold;
  Object? failure;

  @override
  Future<String> export(
    Edit edit,
    VideoStyle style, {
    required String name,
    required bool Function(double) onProgress,
    required void Function() onSaving,
  }) async {
    onProgress(0.5);
    await hold?.future;
    if (!onProgress(0.9)) throw 'cancelled';
    onSaving();
    if (failure != null) throw failure!;
    exported.add(edit);
    names.add(name);
    return 'x.mp4';
  }
}

/// 20261225 - Keeps projects in memory, and can be full, broken or slow. Give
/// the same one to a second container to act out a reload.
class FakeStorage implements ProjectStorage {
  String? text;
  final media = <int, MediaItem>{};
  final reads = <(int, bool)>[];
  int textWrites = 0;
  int _lastId = 0;

  /// Names of files that do not fit.
  final tooBig = <String>{};
  Object? openFailure;
  Object? writeFailure;
  Completer<void>? hold;

  /// Names of files the browser can no longer read.
  final unreadable = <String>{};
  void Function()? _onClosed;
  bool _isClosed = false;

  /// 20261230 - Closes the storage the way a browser does, with or without
  /// deleting what is in it.
  void close({required bool clear}) {
    _isClosed = true;
    if (clear) {
      text = null;
      media.clear();
      _lastId = 0;
    }
    _onClosed!();
  }

  void _checkOpen() {
    if (_isClosed) throw 'The database connection is closing.';
  }

  @override
  Future<String?> open({required void Function() onClosed}) async {
    if (openFailure != null) throw openFailure!;
    _onClosed = onClosed;
    return text;
  }

  @override
  Future<Set<int>> reopen() async {
    if (openFailure != null) throw openFailure!;
    _isClosed = false;
    return media.keys.toSet();
  }

  @override
  Future<void> writeProjects(String value) async {
    _checkOpen();
    if (writeFailure != null) throw writeFailure!;
    text = value;
    textWrites++;
  }

  @override
  Future<int> addMedia(MediaItem item) async {
    await hold?.future;
    _checkOpen();
    if (unreadable.contains(item.name)) throw 'not readable';
    if (tooBig.contains(item.name)) throw StorageFullException();
    media[++_lastId] = item;
    return _lastId;
  }

  @override
  Future<MediaItem> readMedia(int id, {required bool asVoice}) async {
    await hold?.future;
    reads.add((id, asVoice));
    return media[id] ?? (throw 'gone');
  }

  @override
  Future<bool> keepOnlyMedia(Set<int> ids) async {
    _checkOpen();
    final before = media.length;
    media.removeWhere((id, _) => !ids.contains(id));
    return media.length < before;
  }
}
