import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../features/project/models/media_item.dart';
import '../project_storage.dart';
import 'media_js.dart';
import 'media_loader.dart';

const _name = 'tiktokeditor';
const _mediaStore = 'media';
const _textStore = 'text';

/// 20261225 - A loaded file as it is kept, with what was measured in it. The
/// decoded sound is left out, because browsers cannot store it.
extension type _Stored._(JSObject _) implements JSObject {
  external factory _Stored({
    web.File file,
    double duration,
    JSFloat64Array loudness,
    JSArray<JSUint8Array> thumbs,
    String sheet,
  });
  external web.File get file;
  external double get duration;
  external JSFloat64Array get loudness;
  external JSArray<JSUint8Array> get thumbs;
  external String get sheet;
}

/// 20261225 - Keeps projects in the browser's own database, on this computer.
class BrowserProjectStorage implements ProjectStorage {
  /// Null once the browser has closed it.
  web.IDBDatabase? _database;
  late void Function() _onClosed;

  /// 20261225 - Opens the database, unless another window is using it: two
  /// windows would overwrite each other's projects.
  @override
  Future<String?> open({required void Function() onClosed}) async {
    _onClosed = onClosed;
    try {
      if (!await _claim()) {
        throw 'tiktokeditor is already open in another window, which keeps '
            'the saved projects. Work in this window is not saved, so export '
            'it before you leave.';
      }
      await _connect();
      final text = await _run(_textStore, (s) => s.get(_name.toJS));
      // Asks the browser not to clear the projects when the disk fills up.
      unawaited(_keepForGood());
      return (text as JSString?)?.toDart;
    } on String {
      rethrow;
    } catch (e) {
      throw 'This browser cannot save your projects, so a reload loses them: '
          '${jsMessage(e)}';
    }
  }

  /// 20261230 - Opens the database, and makes it when it is not there.
  Future<void> _connect() async {
    final request = web.window.indexedDB.open(_name, 1);
    request.onupgradeneeded = ((web.Event _) {
      (request.result as web.IDBDatabase)
        ..createObjectStore(
          _mediaStore,
          web.IDBObjectStoreParameters(autoIncrement: true),
        )
        ..createObjectStore(_textStore);
    }).toJS;
    final database = await _answer(request) as web.IDBDatabase;
    database.onclose = ((web.Event _) => _closed(database)).toJS;
    _database = database;
  }

  /// 20261230 - Lets go of a database the browser closed. Chrome does this when
  /// it clears the app's data, such as on a full disk.
  void _closed(web.IDBDatabase database) {
    if (!identical(_database, database)) return;
    _database = null;
    _onClosed();
  }

  @override
  Future<Set<int>> reopen() async {
    if (_database == null) await _connect();
    final keys = await _run(_mediaStore, (s) => s.getAllKeys());
    return {for (final k in (keys! as JSArray<JSNumber>).toDart) k.toDartInt};
  }

  /// 20261225 - Holds a lock until the page closes. Answers false when another
  /// window has it. A page that is reloading may need a moment to let go.
  Future<bool> _claim() {
    final claimed = Completer<bool>();
    web.window.navigator.locks
        .request(
          _name,
          web.LockOptions(signal: web.AbortSignal.timeout(3000)),
          ((web.Lock? _) {
            claimed.complete(true);
            return Completer<JSAny?>().future.toJS;
          }).toJS,
        )
        .toDart
        .then((_) {}, onError: (Object _) => claimed.complete(false));
    return claimed.future;
  }

  /// 20261225 - Asks for storage that is not cleared by itself. Saving works
  /// either way.
  Future<void> _keepForGood() async {
    try {
      await web.window.navigator.storage.persist().toDart;
    } catch (_) {}
  }

  @override
  Future<void> writeProjects(String text) =>
      _run(_textStore, (s) => s.put(text.toJS, _name.toJS), write: true);

  @override
  Future<int> addMedia(MediaItem item) async {
    final id = await _run(
      _mediaStore,
      (s) => s.add(
        _Stored(
          file: handleOf(item).file,
          duration: item.duration,
          loudness: Float64List.fromList(item.loudness).toJS,
          thumbs: [for (final t in item.thumbs) t.toJS].toJS,
          sheet: item.sheet,
        ),
      ),
      write: true,
    );
    return (id! as JSNumber).toDartInt;
  }

  /// 20261225 - Reads the sound again, and uses the stored frames and loudness.
  /// A voiceover is quick to measure and has its silent gaps shortened again.
  @override
  Future<MediaItem> readMedia(int id, {required bool asVoice}) async {
    final stored = await _run(_mediaStore, (s) => s.get(id.toJS)) as _Stored?;
    if (stored == null) throw 'This file is no longer saved.';
    if (asVoice) return loadMedia(stored.file, asVoice: true);
    try {
      final audio = await editorMedia.readSound(stored.file).toDart;
      return MediaItem(
        name: stored.file.name,
        duration: stored.duration,
        loudness: stored.loudness.toDart,
        handle: MediaHandle(stored.file, audio),
        thumbs: [for (final t in stored.thumbs.toDart) t.toDart],
        sheet: stored.sheet,
      );
    } catch (e) {
      throw jsMessage(e);
    }
  }

  @override
  Future<bool> keepOnlyMedia(Set<int> ids) async {
    final keys = await _run(_mediaStore, (s) => s.getAllKeys());
    final unused = [
      for (final key in (keys! as JSArray<JSNumber>).toDart)
        if (!ids.contains(key.toDartInt)) key,
    ];
    for (final key in unused) {
      await _run(_mediaStore, (s) => s.delete(key), write: true);
    }
    return unused.isNotEmpty;
  }

  /// 20261225 - Makes one request in its own transaction, and waits until a
  /// write is really stored.
  Future<JSAny?> _run(
    String store,
    web.IDBRequest Function(web.IDBObjectStore) ask, {
    bool write = false,
  }) async {
    final done = Completer<void>();
    final database = _database;
    if (database == null) throw 'The browser closed the storage.';
    final web.IDBTransaction transaction;
    try {
      transaction = database.transaction(
        store.toJS,
        write ? 'readwrite' : 'readonly',
      );
    } catch (e) {
      // 20261230 - It is closing, and may not have said so yet.
      _closed(database);
      throw jsMessage(e);
    }
    final web.IDBRequest request;
    transaction
      ..oncomplete = ((web.Event _) => done.complete()).toJS
      ..onabort = ((web.Event _) {
        final error = transaction.error;
        done.completeError(
          error?.name == 'QuotaExceededError'
              ? StorageFullException()
              : error?.message ?? 'The browser stopped it.',
        );
      }).toJS;
    try {
      request = ask(transaction.objectStore(store));
    } catch (e) {
      done.future.ignore();
      throw jsMessage(e);
    }
    await done.future;
    return request.result;
  }

  /// 20261225 - Waits for a request that has no transaction of its own.
  Future<JSAny?> _answer(web.IDBRequest request) {
    final done = Completer<JSAny?>();
    request
      ..onsuccess = ((web.Event _) => done.complete(request.result)).toJS
      ..onerror = ((web.Event _) => done.completeError(
        request.error?.message ?? 'The database did not open.',
      )).toJS;
    return done.future;
  }
}
