import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/project_storage.dart';
import '../project/models/media_item.dart';
import '../project/notifier.dart';
import '../project/saved_project.dart';
import '../project/state.dart';
import 'notifier.dart';

/// 20261225 - How long changes are gathered before they are saved.
const savePause = Duration(milliseconds: 500);

/// 20261225 - Provides the saving of open projects.
final savingProvider = NotifierProvider<SavingNotifier, SavingState>(
  SavingNotifier.new,
);

/// 20261225 - The open projects in tab order, renewed when any of them changes.
final _openProjects = Provider.autoDispose<List<ProjectState>>(
  (ref) => [
    for (final n in ref.watch(editorProvider.select((e) => e.projects)))
      ref.watch(projectProvider(n)),
  ],
);

/// 20261225 - What the person should know about saving.
class SavingState {
  /// 20261225 - Creates the state; with no arguments, all is well.
  const SavingState({this.restoring, this.lost, this.unsaved});

  /// What is being brought back, or null once the editor can be used.
  final String? restoring;

  /// What could not be brought back.
  final String? lost;

  /// Why the latest work is not saved.
  final String? unsaved;

  /// 20261225 - Everything that went wrong, or null.
  String? get problem =>
      lost == null && unsaved == null ? null : [?lost, ?unsaved].join('\n');
}

/// 20261225 - Saves the open projects shortly after each change, and brings them
/// back on the next visit. API keys belong to the AI choice, which is not saved.
class SavingNotifier extends Notifier<SavingState> {
  /// False until [restore] is done, and for good when the storage can't be used.
  bool _on = false;
  bool _changed = false;

  /// True when the last save did not work. The next change tries again.
  bool _failed = false;
  bool _saving = false;
  Timer? _timer;

  /// The storage's id of each file it has.
  final _ids = <MediaItem, int>{};

  /// Files that did not fit. They are tried again once something is deleted.
  final _left = <MediaItem>{};

  /// Files the browser could not store for another reason, such as a copy it
  /// deleted. Each save tries them again.
  final _unreadable = <MediaItem>{};

  /// True once the browser has closed the storage by itself, until it is open
  /// again.
  bool _closed = false;

  /// True when the storage was opened again since the last change.
  bool _reopened = false;

  /// True when files were gone once the storage was open again.
  bool _cleared = false;
  String? _written;
  Set<int>? _kept;

  /// The last text shown, so a dismissed one does not come straight back.
  String? _told;

  /// 20261225 - Watches the open projects.
  @override
  SavingState build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(_openProjects, (_, _) => _change());
    ref.listen(editorProvider.select((e) => e.current), (_, _) => _change());
    return const SavingState();
  }

  /// 20261225 - True when leaving the page now would lose something: work not
  /// saved yet, or an AI edit or export that would be cut off.
  bool get wouldLoseWork =>
      ref.read(editorProvider.notifier).hasWork &&
      (!_on ||
          _changed ||
          _failed ||
          _saving ||
          _closed ||
          _left.isNotEmpty ||
          _unreadable.isNotEmpty ||
          ref.read(_openProjects).any((p) => p.busy != null));

  /// 20261225 - Hides the problem on screen.
  void dismiss() => state = const SavingState();

  /// 20261225 - Brings back the projects of the last visit, then starts saving.
  /// Call once, before anything is edited.
  Future<void> restore() async {
    const what = 'Bringing back your projects';
    state = const SavingState(restoring: what);
    final storage = ref.read(projectStorageProvider);
    final lost = <String>[];
    try {
      _written = await storage.open(onClosed: _onClosed);
      if (!ref.mounted) return;
    } catch (e) {
      // 20261225 - Saving stays off, so nothing stored is overwritten.
      if (ref.mounted) state = SavingState(unsaved: '$e');
      return;
    }
    try {
      if (_written case final text?) await _bringBack(text, what, lost);
    } catch (_) {
      lost.add('The saved projects could not be read.');
    }
    if (!ref.mounted) return;
    _on = true;
    state = SavingState(lost: lost.isEmpty ? null : lost.join('\n'));
    _schedule();
  }

  /// 20261225 - Opens the projects in [text] and adds what is missing to [lost].
  Future<void> _bringBack(String text, String what, List<String> lost) async {
    final saved = jsonDecode(text) as Map<String, dynamic>;
    final entries = (saved['projects'] as List).cast<Map<String, dynamic>>();
    final files = {
      for (final entry in entries)
        for (final m in savedMedia(entry))
          if (m.id != null) m,
    };
    final found = <int, MediaItem>{};
    for (final (i, file) in files.indexed) {
      state = SavingState(
        restoring: '$what: ${file.name} (${i + 1} of ${files.length})',
      );
      try {
        // 20261225 - One at a time to spare memory, as when they were added.
        final item = await ref
            .read(projectStorageProvider)
            .readMedia(file.id!, asVoice: file.asVoice);
        found[file.id!] = item;
        _ids[item] = file.id!;
      } catch (_) {
        // Named below, with its project.
      }
      if (!ref.mounted) return;
    }
    final projects = <ProjectState>[];
    for (final entry in entries) {
      final name = 'Project ${entry['number']}';
      try {
        projects.add(projectFromJson(entry, (id) => found[id]));
      } catch (_) {
        lost.add('$name could not be brought back.');
        continue;
      }
      final gone = [
        for (final m in savedMedia(entry))
          if (!found.containsKey(m.id)) m.name,
      ];
      if (gone.isEmpty) continue;
      lost.add(
        'Not saved, or no longer readable: ${gone.join(', ')}. $name came back '
        'without them and their shots, so add them again.',
      );
    }
    if (!projects.any((p) => p.hasWork)) return;
    ref
        .read(editorProvider.notifier)
        .restore(projects, (saved['current'] as num?)?.toInt());
  }

  /// 20261230 - Saves what the person changed.
  void _change() {
    _reopened = false;
    _schedule();
  }

  /// 20261230 - Saves everything again after the browser closed the storage. If
  /// that just happened, waits for the next change: a full disk would be filled
  /// and cleared without end.
  void _onClosed() {
    _closed = true;
    if (!_on) return;
    if (!_reopened) return _schedule();
    _told =
        'The browser cleared the saved projects again, so they are not saved. '
        'Free some disk space, then change anything to save them.';
    state = SavingState(unsaved: _told);
  }

  /// 20261225 - Saves soon. A long drag is still saved along the way.
  void _schedule() {
    if (!_on) return;
    _changed = true;
    if (!_saving) _timer ??= Timer(savePause, _save);
  }

  /// 20261225 - Saves everything as it is now, then tells the person if some of
  /// it could not be.
  Future<void> _save() async {
    _timer = null;
    _saving = true;
    _changed = _failed = false;
    String? problem;
    try {
      problem = await _store();
    } on StorageFullException {
      problem =
          "The browser's storage is full, so the latest changes are not saved. "
          'Close projects you have exported to make room.';
      _failed = true;
    } catch (e) {
      problem = 'The latest changes are not saved: $e';
      _failed = true;
    }
    if (!ref.mounted) return;
    _saving = false;
    if (_changed) _schedule();
    // 20261230 - The next save opens the storage again, so nothing is lost yet.
    if (_closed && _changed) return;
    final cleared = _cleared && !_failed;
    if (cleared) _cleared = false;
    if (cleared || problem != _told) {
      _told = problem;
      state = SavingState(
        lost: cleared
            ? 'The browser cleared the saved projects, most likely because the '
                  'disk is almost full. What is still open is saved again. Free '
                  'some disk space, or it can happen again.'
            : state.lost,
        unsaved: problem,
      );
    }
  }

  /// 20261225 - Stores new files, then the text, then deletes files no longer
  /// used, so the saved text never points at a file that is not there yet.
  /// Returns what the person should know, or null.
  Future<String?> _store() async {
    final storage = ref.read(projectStorageProvider);
    if (_closed) {
      final kept = await storage.reopen();
      _closed = false;
      _reopened = true;
      final before = _ids.length;
      _ids.removeWhere((_, id) => !kept.contains(id));
      _cleared = _cleared || _ids.length < before;
      _written = _kept = null;
    }
    final projects = ref.read(_openProjects);
    final current = ref.read(editorProvider).current;
    final used = {for (final p in projects) ...mediaOf(p)};
    _left.retainAll(used);
    _unreadable.clear();
    for (final item in used) {
      if (_ids.containsKey(item) || _left.contains(item)) continue;
      try {
        _ids[item] = await storage.addMedia(item);
      } on StorageFullException {
        _left.add(item);
      } catch (_) {
        if (_closed) rethrow;
        _unreadable.add(item);
      }
    }
    final text = jsonEncode({
      'current': current,
      'projects': [for (final p in projects) projectToJson(p, (m) => _ids[m])],
    });
    if (text != _written) {
      await storage.writeProjects(text);
      _written = text;
    }
    _ids.removeWhere((item, _) => !used.contains(item));
    final ids = _ids.values.toSet();
    if (_kept == null || _kept!.difference(ids).isNotEmpty) {
      final freed = await storage.keepOnlyMedia(ids);
      if (freed && _left.isNotEmpty) {
        _left.clear();
        return _store();
      }
    }
    _kept = ids;
    String names(Set<MediaItem> files) => files.map((m) => m.name).join(', ');
    if (_left.isEmpty && _unreadable.isEmpty) return null;
    return [
      if (_left.isNotEmpty)
        "The browser's storage is full, so these files are not saved and a "
            'reload would lose them: ${names(_left)}. '
            'Close projects you have exported to make room.',
      if (_unreadable.isNotEmpty)
        'The browser can no longer read these files, so they are not saved: '
            '${names(_unreadable)}. Remove them and add them again.',
    ].join('\n');
  }
}
