import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiktokeditor/app.dart';
import 'package:tiktokeditor/config/theme.dart';
import 'package:tiktokeditor/config/video_styles.dart';
import 'package:tiktokeditor/features/editor/notifier.dart';
import 'package:tiktokeditor/features/editor/saving.dart';
import 'package:tiktokeditor/features/editor/widgets/script_panel.dart';
import 'package:tiktokeditor/features/editor/widgets/timeline_blocks.dart';
import 'package:tiktokeditor/features/project/models/media_item.dart';
import 'package:tiktokeditor/features/project/notifier.dart';
import 'package:tiktokeditor/services/api.dart';
import 'package:tiktokeditor/services/file_drop.dart';
import 'package:tiktokeditor/services/link_opener.dart';
import 'package:tiktokeditor/services/media_picker.dart';
import 'package:tiktokeditor/services/player.dart';
import 'package:tiktokeditor/services/project_storage.dart';
import 'package:tiktokeditor/services/video_exporter.dart';

import '../../fakes.dart';

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

final _script = find.descendant(
  of: find.byType(ScriptPanel),
  matching: find.byType(TextField),
);

void main() {
  late ProviderContainer container;
  late FakePicker picker;
  late FakeFileDrop files;
  late FakeExporter exporter;
  late FakeStorage storage;

  late List<Map<String, dynamic>> providers;
  late List<String> links;

  late Map<String, dynamic> suggestion;
  setUp(() {
    suggestion = {
      'style': 'color-exchange',
      'reason': 'Each round shows one gift color.',
      'draft': null,
    };
    providers = [
      {'id': 'claude', 'label': 'Claude', 'ready': true},
    ];
    links = [];
  });

  /// 20261225 - The AIs of a Mac where nobody has set one up.
  List<Map<String, dynamic>> noAi() => [
    {
      'id': 'claude',
      'label': 'Claude',
      'ready': false,
      'note': 'Claude Code is not installed.',
    },
    {
      'id': 'codex',
      'label': 'Codex',
      'ready': false,
      'note': 'Codex is not installed.',
    },
    {'id': 'gemini', 'label': 'Gemini', 'ready': true, 'needsKey': true},
  ];

  Future<dynamic> api(String path, [Object? body]) async => switch (path) {
    '/api/providers' => providers,
    '/api/check' => [
      if ('${(body as Map)['text']}'.contains('cure'))
        {'level': 'BLOCK', 'found': 'cure', 'why': 'medical claim'},
    ],
    '/api/styles' => body ?? [],
    '/api/suggest' => suggestion,
    _ => {
      'title': {'brand': 'Swelas', 'product': 'Soap', 'ingredients': ''},
      'shots': [
        {'clip': 1, 'start': 0, 'end': 3},
        {'clip': 1, 'start': 4, 'end': 6},
      ],
      'spoken_lines': ['${(body as Map)['script']}'],
    },
  };

  /// 20261224 - Opens the whole app at desktop size with fake services.
  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    picker = FakePicker();
    files = FakeFileDrop();
    exporter = FakeExporter();
    storage = FakeStorage();
    container = ProviderContainer(
      overrides: [
        apiProvider.overrideWithValue(api),
        playerProvider.overrideWithValue(FakePlayer()),
        mediaPickerProvider.overrideWithValue(picker),
        fileDropProvider.overrideWithValue(files),
        linkOpenerProvider.overrideWithValue(links.add),
        videoExporterProvider.overrideWithValue(exporter),
        projectStorageProvider.overrideWithValue(storage),
      ],
    );
    addTearDown(container.dispose);
    await container.read(editorProvider.notifier).loadAis();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TikTokEditorApp(),
      ),
    );
  }

  /// 20261224 - Adds a clip and a script the way a person does.
  Future<void> fill(WidgetTester tester, String script) async {
    await tester.tap(find.text('Add clips'));
    picker.pick([
      () async => MediaItem(
        name: 'soap.mp4',
        duration: 10,
        loudness: const [],
        handle: Object(),
        thumbs: [_pixel],
      ),
    ]);
    await tester.pump();
    await tester.enterText(_script, script);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the header shows the app icon', (tester) async {
    await open(tester);
    final icon = tester.widget<Image>(find.byKey(const Key('app-icon')));
    expect((icon.image as AssetImage).assetName, appIcon);
    await expectLater(rootBundle.load(appIcon), completes);
  });

  testWidgets('a first-time user without an AI is told how to get one', (
    tester,
  ) async {
    providers = noAi();
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add('${(call.arguments as Map)['text']}');
        }
        return null;
      },
    );
    await open(tester);
    // Gemini needs a key, so it is not chosen for them.
    expect(find.text('Claude Code is not installed.'), findsOneWidget);
    expect(find.text('Get an AI ready'), findsOneWidget);
    expect(find.textContaining('claude.ai/install.sh'), findsOneWidget);
    expect(find.textContaining('codex/install.sh'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Copy').first);
    await tester.tap(find.byTooltip('Copy').first);
    await tester.pump();
    expect(copied, ['curl -fsSL https://claude.ai/install.sh | bash']);

    await tester.ensureVisible(find.text('Claude Code guide'));
    await tester.tap(find.text('Claude Code guide'));
    expect(links, ['https://code.claude.com/docs/en/quickstart']);
  });

  testWidgets('after installing, the guide asks to sign in, then moves on', (
    tester,
  ) async {
    providers = noAi();
    await open(tester);
    providers[1] = {
      ...providers[1],
      'note': 'Codex is not signed in.',
      'signIn': 'codex login',
    };
    await tester.ensureVisible(find.text('Check again'));
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(find.text('codex login'), findsOneWidget);
    expect(find.textContaining('codex/install.sh'), findsNothing);

    providers[1] = {'id': 'codex', 'label': 'Codex', 'ready': true};
    await tester.ensureVisible(find.text('Check again'));
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(find.text('Check again'), findsNothing);
    expect(find.text('Add your clips'), findsWidgets);
    expect(find.text('Codex'), findsOneWidget);
  });

  testWidgets('Gemini can be used without Claude or Codex', (tester) async {
    providers = noAi();
    await open(tester);
    await tester.ensureVisible(find.text('Use a Gemini key instead'));
    await tester.tap(find.text('Use a Gemini key instead'));
    await tester.pumpAndSettle();
    expect(find.text('Check again'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'API key (not saved)'),
      'key',
    );
    await tester.pumpAndSettle();
    expect(find.text('Check again'), findsNothing);
  });

  testWidgets('the guide follows the first video and then leaves', (
    tester,
  ) async {
    await open(tester);
    int done() => find.byIcon(Icons.check_circle).evaluate().length;
    expect(find.text('Press Start'), findsOneWidget);
    expect(done(), 1);
    await fill(tester, 'Soap to po');
    expect(done(), 3);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('Press Start'), findsNothing);
  });

  testWidgets('the setup fits a small window', (tester) async {
    providers = noAi();
    await open(tester);
    tester.view.physicalSize = const Size(1200, 640);
    await tester.pumpAndSettle();
    expect(tester.takeException(), null);
    // Someone coming back from Terminal must see what to press.
    expect(find.text('Check again').hitTestable(), findsOneWidget);
  });

  testWidgets('from an empty project to an exported video', (tester) async {
    await open(tester);
    expect(find.text('Add your clips'), findsWidgets);
    await fill(tester, 'Soap to po');
    expect(find.text('soap.mp4'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('Project 1: Swelas'), findsOneWidget);
    expect(find.text('Swelas Soap'), findsOneWidget);
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(find.text('Saved to x.mp4'), findsOneWidget);
  });

  testWidgets('a prompt gets a suggested style, which can be changed', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(
      find.byKey(const ValueKey('request')),
      'Color exchange with my family',
    );
    await tester.pump();
    await tester.tap(find.text('Suggest style'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Suggested: color-exchange'), findsOneWidget);
    expect(find.textContaining('Each round shows one'), findsOneWidget);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('lucky7bodega').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Style: lucky7bodega'), findsOneWidget);
  });

  testWidgets('a new style is reviewed, named and saved', (tester) async {
    suggestion = {
      'style': 'new',
      'reason': 'The examples hold one shot.',
      'draft': {
        'id': 'desk-tour',
        'summary': 'Quiet desk videos',
        'planning': 'Hold each shot.',
        'titleRule': 'product is the theme.',
        'detailHint': 'Theme',
        'titleTop': 0.15,
        'brandSize': 54,
        'productSize': 96,
        'detailSize': 48,
        'captionSize': 96,
        'captionHeight': 0.6,
        'captionWidth': 0.7,
        'guide': 'Calm.',
      },
    };
    await open(tester);
    await tester.tap(find.text('Add example videos'));
    picker.pick([
      () async => MediaItem(
        name: 'like.mp4',
        duration: 10,
        loudness: const [],
        handle: Object(),
        thumbs: [_pixel],
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('like.mp4'), findsOneWidget);
    await tester.tap(find.text('Suggest style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(find.text('Hold each shot.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('id')), 'my-desk');
    await tester.tap(find.text('Save style'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Style: my-desk'), findsOneWidget);
  });

  testWidgets('a blocked claim warns before a single export', (tester) async {
    await open(tester);
    await fill(tester, 'It can cure');
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('Export all (0)'), findsOneWidget);
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(find.text('This may break TikTok rules'), findsOneWidget);
    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(exporter.exported, isEmpty);
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export anyway'));
    await tester.pumpAndSettle();
    expect(exporter.exported, hasLength(1));
  });

  testWidgets('tabs keep their own text and ask before closing', (
    tester,
  ) async {
    await open(tester);
    await fill(tester, 'first script');
    await tester.tap(find.byTooltip('New project'));
    await tester.pumpAndSettle();
    expect(find.text('first script'), findsNothing);
    await tester.tap(find.text('Project 1'));
    await tester.pumpAndSettle();
    expect(find.text('first script'), findsOneWidget);
    await tester.tap(find.byTooltip('Close project').first);
    await tester.pumpAndSettle();
    expect(find.text('Close Project 1?'), findsOneWidget);
    await tester.tap(find.text('Close project'));
    await tester.pumpAndSettle();
    expect(find.text('Project 1'), findsNothing);
    expect(find.text('Project 2'), findsOneWidget);
  });

  group('several clips chosen together', () {
    /// 20261224 - A file called [name] that can be made to [wait] or break.
    MediaLoader clip(String name, {Future<void>? wait, bool broken = false}) =>
        () async {
          await wait;
          if (broken) throw 'cannot read $name';
          return MediaItem(
            name: name,
            duration: 10,
            loudness: const [],
            handle: Object(),
            thumbs: [_pixel],
          );
        };

    /// 20261224 - Chooses files in Add clips and waits for the question.
    Future<void> choose(WidgetTester tester, List<MediaLoader> files) async {
      await tester.tap(find.text('Add clips'));
      picker.pick(files);
      await tester.pumpAndSettle();
    }

    /// 20261224 - The clip names in each open project, in tab order.
    List<List<String>> clips() => [
      for (final p in container.read(editorProvider).projects)
        [for (final c in container.read(projectProvider(p)).edit.clips) c.name],
    ];

    testWidgets('can all go in the open project', (tester) async {
      await open(tester);
      await choose(tester, [clip('a'), clip('b')]);
      expect(clips(), [<String>[]]);
      await tester.tap(find.text('One video from all'));
      await tester.pumpAndSettle();
      expect(clips(), [
        ['a', 'b'],
      ]);
    });

    testWidgets('can be dropped, and ask the same question', (tester) async {
      await open(tester);
      files.hovering.value = true;
      await tester.pump();
      expect(find.text('Drop to add'), findsOneWidget);
      files.hovering.value = false;
      files.drop!(DroppedFiles(clips: [clip('a'), clip('b')]));
      await tester.pumpAndSettle();
      expect(find.text('Drop to add'), findsNothing);
      // A second drop must not stack another question on the first.
      files.drop!(DroppedFiles(clips: [clip('c'), clip('d')]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('One video from all'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(clips(), [
        ['a', 'b'],
      ]);
    });

    testWidgets('can each get a project, with the same skill', (tester) async {
      await open(tester);
      container
          .read(projectProvider(1).notifier)
          .chooseStyle(styleById('product-video')!);
      await choose(tester, [clip('a'), clip('b'), clip('c')]);
      await tester.tap(find.text('A project for each'));
      await tester.pumpAndSettle();
      expect(clips(), [
        ['a'],
        ['b'],
        ['c'],
      ]);
      expect(container.read(editorProvider).current, 1);
      expect(container.read(projectProvider(3)).style.id, 'product-video');
    });

    testWidgets('leave a project that has clips alone', (tester) async {
      await open(tester);
      await choose(tester, [clip('old')]);
      await choose(tester, [clip('a'), clip('b')]);
      await tester.tap(find.text('A project for each'));
      await tester.pumpAndSettle();
      expect(clips(), [
        ['old'],
        ['a'],
        ['b'],
      ]);
      expect(container.read(editorProvider).current, 2);
    });

    testWidgets('add nothing when the question is dismissed', (tester) async {
      await open(tester);
      await choose(tester, [clip('a'), clip('b')]);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(clips(), [<String>[]]);
    });

    testWidgets('are read one at a time, past one that fails', (tester) async {
      await open(tester);
      final first = Completer<void>();
      var secondAsked = false;
      await choose(tester, [
        clip('a', wait: first.future),
        () {
          secondAsked = true;
          return clip('b', broken: true)();
        },
        clip('c'),
      ]);
      await tester.tap(find.text('A project for each'));
      // A busy project animates, so this would never settle.
      await tester.pump(const Duration(seconds: 1));
      expect(secondAsked, isFalse);
      expect(container.read(projectProvider(3)).busy, isNotNull);
      first.complete();
      await tester.pumpAndSettle();
      expect(clips(), [
        ['a'],
        <String>[],
        ['c'],
      ]);
      expect(container.read(projectProvider(2)).error, 'cannot read b');
      expect(container.read(projectProvider(3)).busy, isNull);
    });
  });

  testWidgets('a shot can be chosen, trimmed, deleted and brought back', (
    tester,
  ) async {
    await open(tester);
    await fill(tester, 'Soap to po');
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    List<double> lengths() => [
      for (final s in container.read(projectProvider(1)).edit.segments)
        s.length,
    ];
    final before = lengths();
    await tester.tap(find.byType(ShotBlock).first);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byIcon(Icons.drag_indicator).last,
      const Offset(-60, 0),
    );
    await tester.pumpAndSettle();
    expect(lengths().first, closeTo(before.first - 1, 0.01));
    await tester.tap(find.byTooltip('Delete shot'));
    await tester.pumpAndSettle();
    expect(lengths(), hasLength(1));
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Undo clip change'));
      await tester.pumpAndSettle();
    }
    expect(lengths(), before);
  });

  testWidgets('the chosen shot can be made faster', (tester) async {
    await open(tester);
    await fill(tester, 'Soap to po');
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    final before = container.read(projectProvider(1)).edit.segments.first;
    await tester.tap(find.byType(ShotBlock).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Shot speed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2x'));
    await tester.pumpAndSettle();
    final after = container.read(projectProvider(1)).edit.segments.first;
    expect(after.length, closeTo(before.length / 2, 1e-9));
    expect(
      find.descendant(
        of: find.byType(ShotBlock).first,
        matching: find.text('2x'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('waits for saved projects, and says what was lost', (
    tester,
  ) async {
    await open(tester);
    storage
      ..text =
          '{"current":4,"projects":[{"number":4,"script":"Kept",'
          '"voice":{"id":9,"name":"voice.mp3"}}]}'
      ..hold = Completer();
    final done = container.read(savingProvider.notifier).restore();
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('voice.mp3'), findsOneWidget);
    expect(find.text('Add clips'), findsNothing);
    storage.hold!.complete();
    await done;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Project 4'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Kept'), findsOneWidget);
    expect(find.textContaining('voice.mp3'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pump();
    expect(find.textContaining('voice.mp3'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('an error can be dismissed', (tester) async {
    await open(tester);
    container.read(projectProvider(1).notifier).setError('boom');
    await tester.pump();
    expect(find.text('boom'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pump();
    expect(find.text('boom'), findsNothing);
  });
}
