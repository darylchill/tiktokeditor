import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:tiktokeditor/config/video_styles.dart';
import 'package:tiktokeditor/features/project/models/edit.dart';
import 'package:tiktokeditor/features/project/models/media_item.dart';
import 'package:tiktokeditor/services/file_drop.dart';
import 'package:tiktokeditor/services/media_picker.dart';
import 'package:tiktokeditor/services/player.dart';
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
