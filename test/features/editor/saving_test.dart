import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiktokeditor/config/video_styles.dart';
import 'package:tiktokeditor/features/ai/notifier.dart';
import 'package:tiktokeditor/features/editor/notifier.dart';
import 'package:tiktokeditor/features/editor/saving.dart';
import 'package:tiktokeditor/features/project/models/media_item.dart';
import 'package:tiktokeditor/features/project/models/segment.dart';
import 'package:tiktokeditor/features/project/models/title_text.dart';
import 'package:tiktokeditor/features/project/notifier.dart';
import 'package:tiktokeditor/features/project/state.dart';
import 'package:tiktokeditor/services/api.dart';
import 'package:tiktokeditor/services/player.dart';
import 'package:tiktokeditor/services/project_storage.dart';

import '../../fakes.dart';

/// 20261225 - One visit to the page. Visits share only the storage.
class _Page {
  /// 20261225 - Opens the page and brings back what was saved.
  static Future<_Page> open(FakeStorage storage) async {
    final page = _Page(storage);
    await page.saving.restore();
    await _tester.pump();
    return page;
  }

  _Page(FakeStorage storage)
    : container = ProviderContainer.test(
        overrides: [
          apiProvider.overrideWithValue(_api),
          playerProvider.overrideWithValue(FakePlayer()),
          projectStorageProvider.overrideWithValue(storage),
        ],
      ) {
    container.listen(savingProvider, (_, _) {});
  }

  final ProviderContainer container;
  SavingNotifier get saving => container.read(savingProvider.notifier);
  String? get problem => container.read(savingProvider).problem;
  EditorNotifier get editor => container.read(editorProvider.notifier);
  List<int> get tabs => container.read(editorProvider).projects;
  int get current => container.read(editorProvider).current;
  ProjectState at(int n) => container.read(projectProvider(n));
  ProjectNotifier edit(int n) => container.read(projectProvider(n).notifier);

  /// 20261225 - Adds files the way the picker does.
  Future<void> add(int n, List<String> names, {bool asVoice = false}) => edit(n)
      .addMedia([
        for (final name in names) () async => _item(name),
      ], asVoice: asVoice);
}

MediaItem _item(String name) =>
    MediaItem(name: name, duration: 10, loudness: const [], handle: Object());

Future<dynamic> _api(String path, [Object? body]) async => switch (path) {
  '/api/check' => [
    if ('${(body as Map)['text']}'.contains('cure'))
      {'level': 'BLOCK', 'found': 'cure', 'why': 'w'},
  ],
  _ => [],
};

late WidgetTester _tester;

/// 20261225 - Lets the text be checked and everything be saved.
Future<void> _saved() => _tester.pump(const Duration(seconds: 3));

/// 20261225 - A test on the widget tester's clock, so no pause is waited for.
void _test(String name, Future<void> Function() body) =>
    testWidgets(name, (tester) async {
      _tester = tester;
      await body();
      await _saved();
    });

void main() {
  late FakeStorage storage;
  setUp(() => storage = FakeStorage());

  _test('a project comes back whole after a reload', () async {
    final before = await _Page.open(storage);
    await before.add(1, ['a.mp4', 'b.mp4']);
    await before.add(1, ['voice.mp3'], asVoice: true);
    await before.edit(1).addExamples([() async => _item('example.mp4')]);
    before.edit(1)
      ..setRequest('fast demo')
      ..setScript('Soap to po')
      ..chooseStyle(styleById('lucky7bodega')!)
      ..setTitle(const TitleText(brand: 'B', product: 'P', ingredients: 'I'))
      ..setLines('one\ntwo')
      ..addToTimeline(0)
      ..addToTimeline(1)
      ..select(1)
      ..setSpeed(2)
      ..trim(1, 1, left: true)
      ..setSaved('x.mp4');
    await _saved();
    expect(before.saving.wouldLoseWork, isFalse);

    final after = await _Page.open(storage);
    final p = after.at(1);
    expect([for (final c in p.edit.clips) c.name], ['a.mp4', 'b.mp4']);
    expect(p.edit.voice!.name, 'voice.mp3');
    expect(p.examples.single.name, 'example.mp4');
    expect(p.request, 'fast demo');
    expect(p.script, 'Soap to po');
    expect(p.style.id, 'lucky7bodega');
    expect(p.styleSource, StyleSource.chosen);
    expect(p.name, 'Project 1: B');
    expect(p.edit.title.product, 'P');
    expect(p.edit.title.ingredients, 'I');
    expect(p.edit.lines, ['one', 'two']);
    final shot = p.edit.segments[1];
    expect((shot.media, shot.start, shot.end, shot.speed), (1, 2, 10, 2));
    expect(p.saved, 'x.mp4');
    after.edit(1).undo();
    expect(after.at(1).edit.segments[1].speed, 1);
    expect(after.problem, isNull);
    // Only the voiceover has its silent gaps shortened when read again.
    expect(
      [
        for (final (id, asVoice) in storage.reads)
          if (asVoice) storage.media[id]!.name,
      ],
      ['voice.mp3'],
    );
  });

  _test('what the AI decided comes back too', () async {
    final first = await _Page.open(storage);
    final learned = VideoStyle.fromJson({
      ...defaultStyle.toJson(),
      'id': 'my-look',
    });
    final clip = _item('a.mp4');
    first
        .edit(1)
        .restore(
          ProjectState(
            number: 1,
            style: learned,
            cutStyle: styleById('swelas'),
            styleSource: StyleSource.suggested,
            styleReason: 'It fits.',
            draft: {'id': 'draft', 'titleTop': 0.2},
            notes: ['n'],
            script: 'A cure',
            examples: [clip],
          ),
        );
    await _saved();
    final p = (await _Page.open(storage)).at(1);
    expect(p.style, learned);
    expect(p.style.summary, learned.summary);
    expect(p.cutStyle!.id, 'swelas');
    expect(p.styleSource, StyleSource.suggested);
    expect(p.styleReason, 'It fits.');
    expect(p.draft, {'id': 'draft', 'titleTop': 0.2});
    expect(p.notes, ['n']);
    expect(p.blocked, isTrue);
  });

  _test('all tabs return in order, and new ones get new numbers', () async {
    final before = await _Page.open(storage);
    before.edit(1).setScript('one');
    before.editor.add();
    before.edit(2).setScript('two');
    before.editor.add();
    before.edit(3).setScript('three');
    before.editor
      ..close(1)
      ..show(2);
    await _saved();
    final after = await _Page.open(storage);
    expect(after.tabs, [2, 3]);
    expect(after.current, 2);
    expect(after.at(3).script, 'three');
    after.editor.add();
    expect(after.tabs, [2, 3, 4]);
  });

  _test('work cut off by a reload is not shown as still running', () async {
    final before = await _Page.open(storage);
    before.edit(1)
      ..setScript('one')
      ..setBusy('Claude is planning the edit')
      ..setError('e');
    await _saved();
    expect(before.saving.wouldLoseWork, isTrue);
    final p = (await _Page.open(storage)).at(1);
    expect(p.busy, isNull);
    expect(p.error, isNull);
  });

  _test('typing does not store a clip again', () async {
    final page = await _Page.open(storage);
    await page.add(1, ['a.mp4']);
    await _saved();
    page.edit(1).setScript('one');
    expect(page.saving.wouldLoseWork, isTrue);
    await _saved();
    expect(page.saving.wouldLoseWork, isFalse);
    expect(storage.media.keys, [1]);
    final writes = storage.textWrites;
    page.edit(1).select(null);
    await _saved();
    expect(storage.textWrites, writes);
  });

  _test('changes made during a save are saved after it', () async {
    final page = await _Page.open(storage);
    storage.hold = Completer();
    await page.add(1, ['a.mp4']);
    await _saved();
    page.edit(1).setScript('typed meanwhile');
    await _saved();
    expect(page.saving.wouldLoseWork, isTrue);
    storage.hold!.complete();
    await _saved();
    expect(storage.text, contains('typed meanwhile'));
    expect(page.saving.wouldLoseWork, isFalse);
  });

  _test('removed clips and closed projects free their space', () async {
    final page = await _Page.open(storage);
    await page.add(1, ['a.mp4', 'b.mp4']);
    page.editor.add();
    await page.add(2, ['c.mp4']);
    await _saved();
    expect(storage.media.length, 3);
    page.edit(1).removeClip(0);
    page.editor.close(2);
    await _saved();
    expect([for (final m in storage.media.values) m.name], ['b.mp4']);
  });

  _test('an example shared by two projects is stored and read once', () async {
    final before = await _Page.open(storage);
    await before.edit(1).addExamples([() async => _item('e.mp4')]);
    before.editor.add();
    before.edit(2).inheritRequest(before.at(1));
    await _saved();
    expect(storage.media.length, 1);
    final after = await _Page.open(storage);
    expect(after.at(2).examples.single, same(after.at(1).examples.single));
    expect(storage.reads.length, 1);
  });

  _test('full storage is explained, and text is still saved', () async {
    storage.tooBig.add('big.mp4');
    final page = await _Page.open(storage);
    await page.add(1, ['big.mp4', 'small.mp4']);
    page.edit(1).setScript('kept');
    await _saved();
    expect(page.problem, contains('storage is full'));
    expect(page.problem, contains('big.mp4'));
    expect(page.problem, isNot(contains('small.mp4')));
    expect(page.saving.wouldLoseWork, isTrue);
    expect(storage.text, contains('kept'));

    page.saving.dismiss();
    page.edit(1).setScript('kept too');
    await _saved();
    expect(page.problem, isNull, reason: 'a dismissed message stays away');
    expect(page.saving.wouldLoseWork, isTrue);
  });

  _test('a clip that did not fit is saved once there is room', () async {
    storage.tooBig.add('big.mp4');
    final page = await _Page.open(storage);
    await page.add(1, ['big.mp4']);
    page.editor.add();
    await page.add(2, ['old.mp4']);
    await _saved();
    storage.tooBig.clear();
    page.editor.close(2);
    await _saved();
    await _saved();
    expect([for (final m in storage.media.values) m.name], ['big.mp4']);
    expect(page.problem, isNull);
    expect(page.saving.wouldLoseWork, isFalse);
  });

  _test('a failed save is shown, and the next one can succeed', () async {
    final page = await _Page.open(storage);
    storage.writeFailure = StorageFullException();
    page.edit(1).setScript('one');
    await _saved();
    expect(page.problem, contains('storage is full'));
    expect(page.saving.wouldLoseWork, isTrue);
    storage.writeFailure = null;
    page.edit(1).setScript('two');
    await _saved();
    expect(page.problem, isNull);
    expect(page.saving.wouldLoseWork, isFalse);
  });

  _test('a clip that is gone is named, and the other shots stay', () async {
    final before = await _Page.open(storage);
    await before.add(1, ['a.mp4', 'b.mp4']);
    await before.add(1, ['voice.mp3'], asVoice: true);
    before.edit(1)
      ..addToTimeline(0)
      ..addToTimeline(1);
    await _saved();
    storage.media.removeWhere((_, m) => m.name != 'b.mp4');
    final after = await _Page.open(storage);
    final edit = after.at(1).edit;
    expect(edit.clips.single.name, 'b.mp4');
    expect(edit.segments.single.media, 0);
    expect(edit.voice, isNull);
    // Older steps point at clip numbers that no longer exist.
    expect(after.at(1).canUndo, isFalse);
    expect(after.problem, contains('Project 1'));
    expect(after.problem, contains('a.mp4'));
    expect(after.problem, contains('voice.mp3'));
    after.edit(1).setScript('x');
    await _saved();
    expect(after.problem, contains('a.mp4'), reason: 'saving does not hide it');
    after.saving.dismiss();
    expect(after.problem, isNull);
  });

  _test('one unreadable project does not take the others with it', () async {
    final before = await _Page.open(storage);
    before.edit(1).setScript('one');
    before.editor.add();
    before.edit(2).setScript('two');
    await _saved();
    final saved = jsonDecode(storage.text!) as Map<String, dynamic>;
    (saved['projects'] as List)[1] = {'number': 2, 'script': 5};
    storage.text = jsonEncode(saved);
    final after = await _Page.open(storage);
    expect(after.tabs, [1]);
    expect(after.current, 1);
    expect(after.at(1).script, 'one');
    expect(after.problem, contains('Project 2'));
  });

  _test('without the storage, the editor works and says so', () async {
    storage
      ..text = 'theirs'
      ..openFailure = 'Open in another window.';
    final page = await _Page.open(storage);
    expect(page.problem, 'Open in another window.');
    expect(page.saving.wouldLoseWork, isFalse);
    page.edit(1).setScript('one');
    await _saved();
    expect(storage.text, 'theirs');
    expect(page.saving.wouldLoseWork, isTrue);
  });

  _test('work cleared by the browser is saved again by itself', () async {
    final page = await _Page.open(storage);
    await page.add(1, ['a.mp4']);
    page.edit(1).setScript('one');
    await _saved();
    storage.close(clear: true);
    expect(page.saving.wouldLoseWork, isTrue);
    await _saved();
    expect(page.problem, contains('cleared'));
    expect(page.saving.wouldLoseWork, isFalse);
    page.edit(1).setScript('two');
    await _saved();

    final after = await _Page.open(storage);
    expect(after.at(1).script, 'two');
    expect(after.at(1).edit.clips.single.name, 'a.mp4');
    expect(after.problem, isNull);
  });

  _test(
    'a closed storage that kept its files does not store them again',
    () async {
      final page = await _Page.open(storage);
      await page.add(1, ['a.mp4']);
      await _saved();
      storage.close(clear: false);
      page.edit(1).setScript('two');
      await _saved();
      expect(storage.media.keys, [1]);
      expect(storage.text, contains('two'));
      expect(page.problem, isNull);
    },
  );

  _test('storage closed during a save is saved after it', () async {
    final page = await _Page.open(storage);
    storage.hold = Completer();
    await page.add(1, ['a.mp4']);
    await _saved();
    storage.close(clear: true);
    storage.hold!.complete();
    await _saved();
    expect(storage.media.values.single.name, 'a.mp4');
    expect(page.saving.wouldLoseWork, isFalse);
  });

  _test(
    'storage that will not open again is tried at the next change',
    () async {
      final page = await _Page.open(storage);
      page.edit(1).setScript('one');
      await _saved();
      storage
        ..openFailure = 'No room.'
        ..close(clear: true);
      await _saved();
      expect(page.problem, contains('No room.'));
      expect(page.saving.wouldLoseWork, isTrue);
      storage.openFailure = null;
      page.edit(1).setScript('two');
      await _saved();
      expect(storage.text, contains('two'));
      expect(page.problem, isNot(contains('No room.')));
      expect(page.saving.wouldLoseWork, isFalse);
    },
  );

  _test('storage cleared over and over is not filled over and over', () async {
    final page = await _Page.open(storage);
    page.edit(1).setScript('one');
    await _saved();
    storage.close(clear: true);
    await _saved();
    final writes = storage.textWrites;
    storage.close(clear: true);
    await _saved();
    expect(storage.textWrites, writes);
    expect(page.saving.wouldLoseWork, isTrue);
    expect(page.problem, contains('not saved'));
    page.edit(1).setScript('two');
    await _saved();
    expect(storage.text, contains('two'));
  });

  _test('an unreadable clip does not stop the script being saved', () async {
    storage.unreadable.add('bad.mp4');
    final page = await _Page.open(storage);
    await page.add(1, ['bad.mp4', 'good.mp4']);
    page.edit(1).setScript('kept');
    await _saved();
    expect(storage.text, contains('kept'));
    expect(storage.media.values.single.name, 'good.mp4');
    expect(page.problem, contains('bad.mp4'));
    expect(page.problem, isNot(contains('storage is full')));
    expect(page.saving.wouldLoseWork, isTrue);
  });

  _test('says what it is doing until the projects are back', () async {
    final before = await _Page.open(storage);
    await before.add(1, ['a.mp4']);
    await _saved();
    storage.hold = Completer();
    final page = _Page(storage);
    final done = page.saving.restore();
    expect(page.container.read(savingProvider).restoring, isNotNull);
    await _tester.pump();
    expect(page.container.read(savingProvider).restoring, contains('a.mp4'));
    storage.hold!.complete();
    await done;
    expect(page.container.read(savingProvider).restoring, isNull);
  });

  _test('an API key is never stored', () async {
    final page = await _Page.open(storage);
    page.container.read(aiProvider.notifier).setApiKey('secret-key');
    page.edit(1).setScript('one');
    await _saved();
    expect(storage.text, contains('one'));
    expect(storage.text, isNot(contains('secret-key')));
  });

  _test('a shot keeps its line, so its label survives', () async {
    final before = await _Page.open(storage);
    await before.add(1, ['a.mp4']);
    final p = before.at(1);
    before
        .edit(1)
        .restore(
          p.copyWith(
            edit: p.edit.copyWith(
              segments: const [Segment(media: 0, start: 0, end: 3, line: 2)],
            ),
          ),
        );
    await _saved();
    expect((await _Page.open(storage)).at(1).edit.segments.single.line, 2);
  });
}
