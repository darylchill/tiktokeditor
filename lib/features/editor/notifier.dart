import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/file_drop.dart';
import '../../services/media_picker.dart';
import '../../services/player.dart';
import '../../services/video_exporter.dart';
import '../ai/notifier.dart';
import '../project/models/media_item.dart';
import '../project/notifier.dart';
import '../project/state.dart';
import '../styles/notifier.dart';
import 'state.dart';

/// 20261224 - Provides the open projects and their queue.
final editorProvider = NotifierProvider<EditorNotifier, EditorState>(
  EditorNotifier.new,
);

/// 20261224 - Opens and closes projects, runs the queue and exports, and keeps
/// the player on the project that is on screen.
class EditorNotifier extends Notifier<EditorState> {
  /// Holding these is what keeps each open project alive.
  final _held = <int, ProviderSubscription<ProjectState>>{};
  int _opened = 0;
  bool _cancelExport = false;

  /// 20261224 - Starts with one empty project.
  @override
  EditorState build() {
    _held.clear();
    final first = _open();
    return EditorState(projects: [first], current: first);
  }

  /// 20261224 - Creates a project, keeps it alive and returns its number.
  int _open() {
    _hold(++_opened);
    return _opened;
  }

  /// 20261225 - Keeps a project alive, and on screen when it is the current one.
  void _hold(int number) {
    _held[number] = ref.listen(projectProvider(number), (_, _) {
      if (number == state.current) _showCurrent();
    });
  }

  /// 20261225 - Opens the [saved] projects of an earlier visit in place of the
  /// empty one. They keep their numbers, which can be part of a file name.
  void restore(List<ProjectState> saved, int? current) {
    final numbers = [for (final p in saved) p.number];
    final empty = {...state.projects}.difference(numbers.toSet());
    for (final p in saved) {
      if (!_held.containsKey(p.number)) _hold(p.number);
      ref.read(projectProvider(p.number).notifier).restore(p);
    }
    _opened = numbers.fold(0, max);
    state = state.copyWith(
      projects: numbers,
      current: numbers.contains(current) ? current : numbers.first,
    );
    _showCurrent();
    for (final number in empty) {
      _held.remove(number)?.close();
    }
  }

  /// 20261224 - Reads a project as it is right now.
  ProjectState _project(int number) => ref.read(projectProvider(number));

  /// 20261224 - Gives the player the latest version of the project on screen.
  void _showCurrent() {
    final project = _project(state.current);
    ref.read(playerProvider).show(project.number, project.edit, project.style);
  }

  /// 20261224 - True when leaving the page would throw work away.
  bool get hasWork => state.projects.any((p) => _project(p).hasWork);

  /// 20261224 - Looks for AIs and learned styles, and shows a failure on the project on screen.
  Future<void> loadAis() async {
    final project = ref.read(projectProvider(state.current).notifier);
    try {
      await ref.read(aiProvider.notifier).load();
      await ref.read(stylesProvider.notifier).load();
      project.setError(null);
    } catch (e) {
      project.setError('$e');
    }
  }

  /// 20261224 - Opens a new project and shows it. A style chosen by hand is kept.
  void add() {
    final from = _project(state.current);
    final number = _open();
    ref.read(projectProvider(number).notifier).inheritStyle(from);
    state = state.copyWith(
      projects: [...state.projects, number],
      current: number,
    );
    _showCurrent();
  }

  /// 20261224 - Brings another tab to the screen.
  void show(int number) {
    if (number == state.current) return;
    state = state.copyWith(current: number);
    _showCurrent();
  }

  /// Closes a project and forgets its work. There is always one left open.
  void close(int number) {
    final index = state.projects.indexOf(number);
    if (index < 0 || _project(number).busy != null) return;
    final left = [...state.projects]..removeAt(index);
    var current = state.current;
    if (left.isEmpty) {
      left.add(current = _open());
    } else if (number == current) {
      current = left[index.clamp(0, left.length - 1)];
    }
    final moved = current != state.current;
    state = state.copyWith(projects: left, current: current);
    if (moved) _showCurrent();
    _held.remove(number)?.close();
  }

  /// 20261224 - Lets the person add clips. Several chosen together may be one
  /// product or many, so [askSplit] gets their count and answers true for a
  /// project each, false for all in the open one, or null to add nothing.
  void pickClips(Future<bool?> Function(int count) askSplit) => ref
      .read(mediaPickerProvider)
      .open(
        asVoice: false,
        onPicked: (loaders) => _addClips(loaders, askSplit),
      );

  /// 20261225 - Adds clips after asking about several. Returns the project that
  /// got the first one, or null when none did.
  Future<({int number, bool split})?> _addClips(
    List<MediaLoader> loaders,
    Future<bool?> Function(int count) askSplit,
  ) async {
    var number = state.current;
    final split = loaders.length > 1 ? await askSplit(loaders.length) : false;
    if (split == null || !ref.mounted) return null;
    if (split) {
      final adding = _addSplit(loaders);
      // The tabs are open by now, and the person may switch while files load.
      number = state.current;
      await adding;
    } else {
      // A queue may have started on it while the question was open.
      if (_saysBusy(number)) return null;
      await ref
          .read(projectProvider(number).notifier)
          .addMedia(loaders, asVoice: false);
    }
    return (number: number, split: split);
  }

  /// 20261225 - True, with a note on screen, when a project can't take files.
  bool _saysBusy(int number) {
    if (_project(number).busy == null) return false;
    ref
        .read(projectProvider(number).notifier)
        .setError('This project is busy. Add the files again when it is done.');
    return true;
  }

  /// 20261224 - Lets the person add a voiceover to the project on screen.
  void pickVoice() => ref
      .read(mediaPickerProvider)
      .open(
        asVoice: true,
        onPicked: (loaders) => ref
            .read(projectProvider(state.current).notifier)
            .addMedia(loaders, asVoice: true),
      );

  /// 20261225 - Lets the person add videos to copy the editing from.
  void pickExamples() => ref
      .read(mediaPickerProvider)
      .open(
        asVoice: false,
        onPicked: (loaders) => ref
            .read(projectProvider(state.current).notifier)
            .addExamples(loaders),
      );

  /// 20261225 - Adds files dropped on the page: videos as clips, as [pickClips]
  /// does, and one sound file as the voiceover. Says why any were left out.
  Future<void> addDropped(
    DroppedFiles files,
    Future<bool?> Function(int count) askSplit,
  ) async {
    var number = state.current;
    if (_saysBusy(number)) return;
    var split = false;
    if (files.clips.isNotEmpty) {
      final added = await _addClips(files.clips, askSplit);
      if (added == null) return;
      (:number, :split) = added;
    } else {
      ref.read(projectProvider(number).notifier).setError(null);
    }
    // Reading files takes a while, and the project may be closed by now.
    if (!ref.mounted || !state.projects.contains(number)) return;
    final project = ref.read(projectProvider(number).notifier);
    final problems = <String>[
      ?_project(number).error,
      if (files.others.isNotEmpty)
        'Not a video or sound file: ${files.others.join(', ')}.',
    ];
    if (files.voices.isNotEmpty) {
      if (split) {
        problems.add(
          'The voiceover was not added, because each clip has its own project.',
        );
      } else if (files.voices.length > 1) {
        problems.add('A video has one voiceover, so drop only one sound file.');
      } else if (_project(number).edit.voice != null) {
        problems.add('Remove the voiceover first, then drop the new one.');
      } else {
        project.setError(null);
        await project.addMedia(files.voices, asVoice: true);
        if (!ref.mounted || !state.projects.contains(number)) return;
        problems.addAll([?_project(number).error]);
      }
    }
    project.setError(problems.isEmpty ? null : problems.join('\n'));
  }

  /// 20261224 - Gives each clip its own project and shows the first. The open
  /// project takes one only if it has no clips yet.
  Future<void> _addSplit(List<MediaLoader> loaders) async {
    final open = _project(state.current);
    final free = open.edit.clips.isEmpty && open.busy == null;
    final numbers = <int>[];
    for (var i = 0; i < loaders.length; i++) {
      if (i > 0 || !free) {
        add();
        ref.read(projectProvider(state.current).notifier).inheritRequest(open);
      }
      numbers.add(state.current);
    }
    show(numbers.first);
    final projects = [
      for (final n in numbers) ref.read(projectProvider(n).notifier),
    ];
    // 20261224 - Large files are read one at a time to spare memory. Waiting
    // projects are busy, so they can't be closed or given other clips.
    for (final p in projects) {
      p.setBusy('Waiting to read its clip');
    }
    for (final (i, p) in projects.indexed) {
      p.setBusy(null);
      await p.addMedia([loaders[i]], asVoice: false);
    }
  }

  /// Runs Start on every project that is ready and has no edit yet, several at
  /// a time when the AI can take it.
  Future<void> editAll() => _run(
    'Editing',
    (p) => p.canEdit(ref.read(aiProvider)),
    (number) => ref.read(projectProvider(number).notifier).start(),
    atOnce: ref.read(aiProvider).editsAtOnce,
  );

  /// Exports every finished edit, one at a time, holding back any with a
  /// blocked claim.
  Future<void> exportAll() =>
      _run('Exporting', (p) => p.canExport, (number) async {
        // Text typed a moment ago may not have been checked yet.
        await ref.read(projectProvider(number).notifier).checkRules();
        if (!ref.mounted) return;
        if (!state.stopping && _project(number).canExport) await export(number);
      });

  /// Starts projects in tab order, up to [atOnce] together. Each one that ends
  /// lets the next in. Projects that become ready while it runs join in, and
  /// one that fails does not stop the rest.
  Future<void> _run(
    String label,
    bool Function(ProjectState) wanted,
    Future<void> Function(int) work, {
    int atOnce = 1,
  }) async {
    if (state.queue != null) return;
    state = state.copyWith(queue: () => label, stopping: false);
    final tried = <int>{};
    final running = <Future<void>>{};
    try {
      while (true) {
        while (ref.mounted && !state.stopping && running.length < atOnce) {
          final next = state.projects
              .where((p) => !tried.contains(p) && wanted(_project(p)))
              .firstOrNull;
          if (next == null) break;
          tried.add(next);
          late final Future<void> job;
          job = work(next).whenComplete(() => running.remove(job));
          running.add(job);
        }
        if (running.isEmpty) break;
        await Future.any(running);
      }
    } finally {
      if (ref.mounted) {
        state = state.copyWith(queue: () => null, stopping: false);
      }
    }
  }

  /// Stops after the edits under way, and starts no more. An export is
  /// cancelled.
  void stopQueue() {
    if (state.queue == null) return;
    state = state.copyWith(stopping: true);
    if (state.exporting) cancelExport();
  }

  /// 20261224 - Asks the running export to give up at its next step.
  void cancelExport() => _cancelExport = true;

  /// Builds one project's MP4 and saves it in its skill's folder. The project
  /// does not have to be the one on screen.
  Future<void> export(int number) async {
    final before = _project(number);
    if (state.exporting || before.busy != null || before.edit.duration == 0) {
      return;
    }
    ref.read(playerProvider).pause();
    state = state.copyWith(exporting: true);
    _cancelExport = false;
    final project = ref.read(projectProvider(number).notifier)
      ..setError(null)
      ..setBusy('Exporting 0%');
    try {
      final saved = await ref
          .read(videoExporterProvider)
          .export(
            before.edit,
            before.style,
            name: before.fileName,
            onProgress: (value) {
              project.setBusy('Exporting ${(value * 100).round()}%');
              return !_cancelExport;
            },
            onSaving: () => project.setBusy('Exporting: saving the file'),
          );
      project.setSaved(saved);
    } on VideoSaveException catch (e) {
      project.setError(e.message);
    } catch (e) {
      if (!_cancelExport) project.setError('Export failed: $e');
    }
    if (ref.mounted) state = state.copyWith(exporting: false);
    project.setBusy(null);
  }
}
