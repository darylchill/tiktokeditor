import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiktokeditor/config/video_styles.dart';
import 'package:tiktokeditor/features/ai/notifier.dart';
import 'package:tiktokeditor/features/editor/notifier.dart';
import 'package:tiktokeditor/features/editor/state.dart';
import 'package:tiktokeditor/features/project/models/media_item.dart';
import 'package:tiktokeditor/features/project/models/title_text.dart';
import 'package:tiktokeditor/features/project/notifier.dart';
import 'package:tiktokeditor/features/project/state.dart';
import 'package:tiktokeditor/features/styles/notifier.dart';
import 'package:tiktokeditor/services/api.dart';
import 'package:tiktokeditor/services/file_drop.dart';
import 'package:tiktokeditor/services/media_picker.dart';
import 'package:tiktokeditor/services/player.dart';
import 'package:tiktokeditor/services/video_exporter.dart';

import '../../fakes.dart';

void main() {
  late ProviderContainer container;
  late EditorNotifier w;
  late FakePlayer player;
  late FakePicker picker;
  late FakeExporter exporter;
  late List<String> planned;
  Object? offline;
  EditorState tabs() => container.read(editorProvider);
  ProjectState at(int number) => container.read(projectProvider(number));
  ProjectState shown() => at(tabs().current);
  ProjectNotifier edit(int number) =>
      container.read(projectProvider(number).notifier);
  ProjectStatus status(int number) =>
      at(number).status(container.read(aiProvider));
  List<String> exported() => [
    for (final e in exporter.exported) e.lines.single,
  ];
  Completer<void>? hold;
  final holds = <String, Completer<void>>{};

  Future<dynamic> api(String path, [Object? body]) async {
    if (path == '/api/providers') {
      if (offline != null) throw offline!;
      return [
        {'id': 'claude', 'label': 'Claude', 'ready': true},
        {'id': 'codex', 'label': 'Codex', 'ready': true},
        {
          'id': 'ollama',
          'label': 'Local',
          'ready': true,
          'models': ['m'],
        },
      ];
    }
    if (path == '/api/check') {
      return [
        if ('${(body as Map)['text']}'.contains('cure'))
          {'level': 'BLOCK', 'found': 'cure', 'why': 'w'},
      ];
    }
    if (path == '/api/styles') return [];
    if (path == '/api/suggest') {
      return {'style': 'swelas', 'reason': 'r', 'draft': null};
    }
    final script = '${(body as Map)['script']}';
    planned.add(script);
    await (holds[script] ?? hold)?.future;
    if (script == 'fails') throw 'boom';
    return {
      'title': {'brand': script, 'product': '', 'ingredients': ''},
      'shots': [
        {'clip': 1, 'start': 0, 'end': 3},
      ],
      'spoken_lines': [script],
    };
  }

  Future<void> fill(int number, String script) async {
    await edit(number).addMedia([
      () async => MediaItem(
        name: '$script.mp4',
        duration: 10,
        loudness: const [],
        handle: Object(),
      ),
    ], asVoice: false);
    edit(number).setScript(script);
  }

  setUp(() async {
    planned = [];
    hold = null;
    holds.clear();
    offline = null;
    player = FakePlayer();
    picker = FakePicker();
    exporter = FakeExporter();
    container = ProviderContainer.test(
      overrides: [
        apiProvider.overrideWithValue(api),
        playerProvider.overrideWithValue(player),
        mediaPickerProvider.overrideWithValue(picker),
        videoExporterProvider.overrideWithValue(exporter),
      ],
    );
    // The screen does this in the app.
    container.listen(editorProvider, (_, _) {});
    w = container.read(editorProvider.notifier);
    await w.loadAis();
  });

  test('each project keeps its own work and shares the AI', () async {
    await fill(tabs().current, 'one');
    edit(tabs().current).chooseStyle(styleById('product-video')!);
    w.add();
    expect(shown().name, 'Project 2');
    expect(shown().edit.clips, isEmpty);
    expect(shown().script, '');
    expect(shown().style.id, 'product-video');
    container.read(aiProvider.notifier).choose('codex');
    await fill(tabs().current, 'two');
    await edit(tabs().current).start();
    expect(at(1).edit.segments, isEmpty);
    expect(container.read(aiProvider).optionId, 'codex');
    expect(shown().name, 'Project 2: two');
  });

  test('a suggested style is not passed on, a chosen one is', () async {
    await fill(1, 'one');
    await edit(1).start();
    expect(shown().style.id, 'swelas');
    w.add();
    expect(shown().styleSource, StyleSource.none);
    edit(2).chooseStyle(styleById('lucky7bodega')!);
    w.add();
    expect(shown().style.id, 'lucky7bodega');
    expect(shown().styleSource, StyleSource.chosen);
  });

  test('styles learned earlier are loaded with the AIs', () {
    expect(container.read(stylesProvider), videoStyles);
  });

  /// 20261224 - Fills one project per script, starting with the open one.
  Future<void> fillAll(List<String> scripts) async {
    for (final (i, script) in scripts.indexed) {
      if (i > 0) w.add();
      if (script != '') await fill(tabs().current, script);
    }
  }

  test('the edit queue goes in tab order, past a failure', () async {
    await fillAll(['one', 'fails', '', 'three']);
    await w.editAll();
    expect(planned, ['one', 'fails', 'three']);
    expect(tabs().queue, isNull);
    expect(tabs().projects.map(status), [
      ProjectStatus.edited,
      ProjectStatus.failed,
      ProjectStatus.empty,
      ProjectStatus.edited,
    ]);
    planned.clear();
    await w.editAll();
    expect(planned, ['fails'], reason: 'finished edits are left alone');
  });

  test('four edits run at once, and each that ends lets one in', () async {
    final scripts = ['a', 'b', 'fails', 'd', 'e', 'f', 'g'];
    for (final s in scripts) {
      holds[s] = Completer();
    }
    await fillAll(scripts);
    final run = w.editAll();
    await pumpEventQueue();
    expect(planned, ['a', 'b', 'fails', 'd']);
    // The third ends first, and with an error.
    holds['fails']!.complete();
    await pumpEventQueue();
    expect(planned, ['a', 'b', 'fails', 'd', 'e']);
    holds['a']!.complete();
    holds['e']!.complete();
    await pumpEventQueue();
    expect(planned, scripts);
    expect(tabs().queue, 'Editing', reason: 'four are still working');
    for (final s in ['b', 'd', 'f', 'g']) {
      holds[s]!.complete();
    }
    await run;
    expect(planned, scripts, reason: 'each is edited once');
    expect(tabs().queue, isNull);
    expect(tabs().projects.map(status), [
      for (final s in scripts)
        s == 'fails' ? ProjectStatus.failed : ProjectStatus.edited,
    ]);
  });

  test('a project made ready while the queue runs joins it', () async {
    await fill(tabs().current, 'one');
    hold = Completer();
    final run = w.editAll();
    w.add();
    await fill(tabs().current, 'two');
    hold!.complete();
    await run;
    expect(planned, ['one', 'two']);
  });

  test('stopping finishes the edits under way and starts no more', () async {
    await fillAll(['a', 'b', 'c', 'd', 'e']);
    hold = Completer();
    holds['a'] = Completer();
    final run = w.editAll();
    await pumpEventQueue();
    w.stopQueue();
    holds['a']!.complete();
    await pumpEventQueue();
    expect(tabs().stopping, isTrue, reason: 'three are still working');
    hold!.complete();
    await run;
    expect(planned, ['a', 'b', 'c', 'd']);
    expect(tabs().queue, isNull);
    expect(status(4), ProjectStatus.edited);
    expect(status(5), ProjectStatus.ready);
  });

  test('a local AI edits one project at a time', () async {
    container.read(aiProvider.notifier).choose('ollama');
    await fillAll(['one', 'two']);
    hold = Completer();
    final run = w.editAll();
    await pumpEventQueue();
    expect(planned, ['one']);
    hold!.complete();
    await run;
    expect(planned, ['one', 'two']);
  });

  test('exports still run one at a time', () async {
    await fillAll(['one', 'two']);
    await w.editAll();
    exporter.hold = Completer();
    final run = w.exportAll();
    await pumpEventQueue();
    expect(status(1), ProjectStatus.working);
    expect(status(2), ProjectStatus.edited);
    exporter.hold!.complete();
    await run;
    expect(exported(), ['one', 'two']);
  });

  test('the export queue holds back blocked, unedited and saved', () async {
    await fill(tabs().current, 'one');
    w.add();
    await fill(tabs().current, 'cure');
    w.add();
    await fill(tabs().current, 'three');
    await w.editAll();
    w.add();
    await fill(tabs().current, 'four');
    expect(status(2), ProjectStatus.review);
    await w.exportAll();
    expect(exported(), ['one', 'three']);
    exporter.exported.clear();
    await w.exportAll();
    expect(exported(), isEmpty);
  });

  test('text changed just before exporting is checked first', () async {
    await fill(tabs().current, 'one');
    await w.editAll();
    edit(tabs().current).setLines('this can cure');
    await w.exportAll();
    expect(exported(), isEmpty);
  });

  test('stopping during the last check exports nothing', () async {
    await fill(tabs().current, 'one');
    await w.editAll();
    final run = w.exportAll();
    w.stopQueue();
    await run;
    expect(exported(), isEmpty);
  });

  test('closing picks a neighbour, never a busy one, never none', () async {
    final first = tabs().current;
    await fill(first, 'one');
    w.add();
    hold = Completer();
    final run = edit(first).start();
    w.close(first);
    expect(tabs().projects, hasLength(2));
    hold!.complete();
    await run;
    w.close(tabs().current);
    expect(tabs().current, first);
    w.close(first);
    expect(tabs().projects, [3]);
    expect(shown().hasWork, isFalse);
  });

  test('a project replacing the last one starts afresh', () {
    edit(1).chooseStyle(styleById('product-video')!);
    w.close(1);
    expect(shown().number, 2);
    expect(shown().style, defaultStyle);
    expect(shown().styleSource, StyleSource.none);
  });

  test('a closed project is let go', () async {
    await fill(1, 'one');
    w.add();
    expect(w.hasWork, isTrue);
    w.close(1);
    await container.pump();
    expect(w.hasWork, isFalse);
    expect(at(1).edit.clips, isEmpty);
  });

  test('the player follows the project on screen only', () async {
    await fill(1, 'one');
    w.add();
    expect(player.shown.last.$1, 2);
    player.shown.clear();
    await edit(1).start();
    expect(player.shown, isEmpty);
    w.show(1);
    expect(player.shown.single.$1, 1);
    expect(player.shown.single.$2, same(at(1).edit));
  });

  test('chosen files go to the project on screen', () async {
    w.pickVoice();
    picker.pick([
      () async => MediaItem(
        name: 'v.mp3',
        duration: 4,
        loudness: const [],
        handle: Object(),
      ),
    ]);
    await pumpEventQueue();
    expect(shown().edit.voice!.name, 'v.mp3');
  });

  group('dropped files', () {
    /// 20261225 - A file that loads, or fails with "cannot read".
    MediaLoader file(String name, {bool broken = false}) => () async {
      if (broken) throw 'cannot read $name';
      return MediaItem(
        name: name,
        duration: 4,
        loudness: const [],
        handle: Object(),
      );
    };
    List<String> clips(int number) => [
      for (final c in at(number).edit.clips) c.name,
    ];
    Future<bool?> neverAsked(int count) => fail('asked about $count clips');

    test('become a clip and the voiceover', () async {
      await w.addDropped(
        DroppedFiles(clips: [file('a.mp4')], voices: [file('v.mp3')]),
        neverAsked,
      );
      expect(clips(1), ['a.mp4']);
      expect(shown().edit.voice!.name, 'v.mp3');
      expect(shown().error, isNull);
    });

    test('keep every problem on screen', () async {
      await w.addDropped(
        DroppedFiles(
          clips: [file('a.mp4', broken: true)],
          voices: [file('v.mp3')],
          others: ['notes.pdf'],
        ),
        neverAsked,
      );
      expect(shown().edit.voice!.name, 'v.mp3');
      expect(shown().error, contains('cannot read a.mp4'));
      expect(shown().error, contains('notes.pdf'));
    });

    test('never replace a voiceover or guess between two', () async {
      await w.addDropped(
        DroppedFiles(voices: [file('v1.mp3'), file('v2.mp3')]),
        neverAsked,
      );
      expect(shown().edit.voice, isNull);
      expect(shown().error, contains('one voiceover'));
      await w.addDropped(DroppedFiles(voices: [file('v1.mp3')]), neverAsked);
      await w.addDropped(DroppedFiles(voices: [file('v2.mp3')]), neverAsked);
      expect(shown().edit.voice!.name, 'v1.mp3');
      expect(shown().error, contains('Remove the voiceover'));
    });

    test('replace the last problem instead of adding to it', () async {
      const files = DroppedFiles(others: ['notes.pdf']);
      await w.addDropped(files, neverAsked);
      final first = shown().error;
      await w.addDropped(files, neverAsked);
      expect(first, contains('notes.pdf'));
      expect(shown().error, first);
    });

    test('can each get a project, without the voiceover', () async {
      await w.addDropped(
        DroppedFiles(
          clips: [file('a.mp4'), file('b.mp4')],
          voices: [file('v.mp3')],
        ),
        (count) async => true,
      );
      expect(clips(1), ['a.mp4']);
      expect(clips(2), ['b.mp4']);
      expect(at(1).edit.voice, isNull);
      expect(tabs().current, 1);
      expect(shown().error, contains('voiceover was not added'));
    });

    test('add nothing when the question is dismissed', () async {
      await w.addDropped(
        DroppedFiles(
          clips: [file('a.mp4'), file('b.mp4')],
          voices: [file('v.mp3')],
        ),
        (count) async => null,
      );
      expect(clips(1), isEmpty);
      expect(shown().edit.voice, isNull);
    });

    test('say so when the project got busy during the question', () async {
      await w.addDropped(
        DroppedFiles(
          clips: [file('a.mp4'), file('b.mp4')],
          voices: [file('v.mp3')],
        ),
        (count) async {
          edit(1).setBusy('Editing');
          return false;
        },
      );
      expect(clips(1), isEmpty);
      expect(shown().edit.voice, isNull);
      expect(shown().error, contains('busy'));
    });

    test('are refused with a reason while the project is busy', () async {
      edit(1).setBusy('Editing');
      await w.addDropped(DroppedFiles(clips: [file('a.mp4')]), neverAsked);
      expect(clips(1), isEmpty);
      expect(shown().error, contains('busy'));
    });
  });

  test('a server that does not answer is shown, then cleared', () async {
    offline = 'not answering';
    await w.loadAis();
    expect(shown().error, 'not answering');
    expect(container.read(aiProvider).options, hasLength(3));
    offline = null;
    await w.loadAis();
    expect(shown().error, isNull);
  });

  test('a video is named after its product, or else its project', () async {
    await fill(1, 'Gluta Fairy 6-in-1!');
    await edit(1).start();
    w.add();
    await fill(2, 'no title');
    await edit(2).start();
    edit(2).setTitle(const TitleText(ingredients: 'Vitamin C'));
    await w.exportAll();
    expect(exporter.names, ['gluta-fairy-6-in-1', 'project-2']);
  });

  group('export', () {
    setUp(() async {
      await fill(1, 'one');
      await edit(1).start();
    });

    test('shows progress, runs alone and says where it went', () async {
      exporter.hold = Completer();
      final run = w.export(1);
      expect(tabs().exporting, isTrue);
      expect(at(1).busy, 'Exporting 50%');
      expect(player.pauses, 1);
      await w.export(1);
      exporter.hold!.complete();
      await run;
      expect(exported(), ['one']);
      expect(status(1), ProjectStatus.saved);
      expect(at(1).saved, 'x.mp4');
      expect(tabs().exporting, isFalse);
    });

    test('uses the edit from when it began', () async {
      exporter.hold = Completer();
      final run = w.export(1);
      edit(1).setLines('later');
      exporter.hold!.complete();
      await run;
      expect(exported(), ['one']);
    });

    test('cancelling leaves no error', () async {
      exporter.hold = Completer();
      final run = w.export(1);
      w.cancelExport();
      exporter.hold!.complete();
      await run;
      expect(exported(), isEmpty);
      expect(status(1), ProjectStatus.edited);
    });

    test('stopping the queue cancels the export it is on', () async {
      exporter.hold = Completer();
      final run = w.exportAll();
      await pumpEventQueue();
      w.stopQueue();
      exporter.hold!.complete();
      await run;
      expect(exported(), isEmpty);
      expect(tabs().queue, isNull);
      expect(tabs().exporting, isFalse);
    });

    test('says why it failed, or where an unsaved video went', () async {
      exporter.failure = 'no encoder';
      await w.export(1);
      expect(at(1).error, 'Export failed: no encoder');
      exporter.failure = VideoSaveException('It is in Downloads.');
      await w.export(1);
      expect(at(1).error, 'It is in Downloads.');
      expect(at(1).busy, isNull);
    });
  });
}
