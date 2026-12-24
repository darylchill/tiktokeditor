import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiktokeditor/config/video_styles.dart';
import 'package:tiktokeditor/features/ai/notifier.dart';
import 'package:tiktokeditor/features/editor/notifier.dart';
import 'package:tiktokeditor/features/editor/state.dart';
import 'package:tiktokeditor/features/project/models/media_item.dart';
import 'package:tiktokeditor/features/project/notifier.dart';
import 'package:tiktokeditor/features/project/state.dart';
import 'package:tiktokeditor/services/api.dart';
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

  Future<dynamic> api(String path, [Object? body]) async {
    if (path == '/api/providers') {
      if (offline != null) throw offline!;
      return [
        {'id': 'claude', 'label': 'Claude', 'ready': true},
        {'id': 'codex', 'label': 'Codex', 'ready': true},
      ];
    }
    if (path == '/api/check') {
      return [
        if ('${(body as Map)['text']}'.contains('cure'))
          {'level': 'BLOCK', 'found': 'cure', 'why': 'w'},
      ];
    }
    final script = '${(body as Map)['script']}';
    planned.add(script);
    await hold?.future;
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

  test('the edit queue goes in order, one at a time, past a failure', () async {
    await fill(tabs().current, 'one');
    for (final script in ['fails', '', 'three']) {
      w.add();
      if (script != '') await fill(tabs().current, script);
    }
    hold = Completer();
    final run = w.editAll();
    await pumpEventQueue();
    expect(planned, ['one']);
    expect(status(1), ProjectStatus.working);
    hold!.complete();
    await run;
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

  test('stopping finishes the current project only', () async {
    await fill(tabs().current, 'one');
    w.add();
    await fill(tabs().current, 'two');
    hold = Completer();
    final run = w.editAll();
    await pumpEventQueue();
    w.stopQueue();
    hold!.complete();
    await run;
    expect(planned, ['one']);
    expect(status(1), ProjectStatus.edited);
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

  test('a project replacing the last one starts with the first skill', () {
    edit(1).chooseStyle(styleById('product-video')!);
    w.close(1);
    expect(shown().number, 2);
    expect(shown().style, videoStyles.first);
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
    w.pickMedia(asVoice: true);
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

  test('a server that does not answer is shown, then cleared', () async {
    offline = 'not answering';
    await w.loadAis();
    expect(shown().error, 'not answering');
    expect(container.read(aiProvider).options, hasLength(2));
    offline = null;
    await w.loadAis();
    expect(shown().error, isNull);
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
