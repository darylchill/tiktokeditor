import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiktokeditor/app.dart';
import 'package:tiktokeditor/features/editor/notifier.dart';
import 'package:tiktokeditor/features/editor/widgets/timeline_blocks.dart';
import 'package:tiktokeditor/features/project/models/media_item.dart';
import 'package:tiktokeditor/features/project/notifier.dart';
import 'package:tiktokeditor/services/api.dart';
import 'package:tiktokeditor/services/media_picker.dart';
import 'package:tiktokeditor/services/player.dart';
import 'package:tiktokeditor/services/video_exporter.dart';

import '../../fakes.dart';

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  late ProviderContainer container;
  late FakePicker picker;
  late FakeExporter exporter;

  Future<dynamic> api(String path, [Object? body]) async => switch (path) {
    '/api/providers' => [
      {'id': 'claude', 'label': 'Claude', 'ready': true},
    ],
    '/api/check' => [
      if ('${(body as Map)['text']}'.contains('cure'))
        {'level': 'BLOCK', 'found': 'cure', 'why': 'medical claim'},
    ],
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
    exporter = FakeExporter();
    container = ProviderContainer(
      overrides: [
        apiProvider.overrideWithValue(api),
        playerProvider.overrideWithValue(FakePlayer()),
        mediaPickerProvider.overrideWithValue(picker),
        videoExporterProvider.overrideWithValue(exporter),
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
    await tester.enterText(find.byType(TextField).first, script);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('from an empty project to an exported video', (tester) async {
    await open(tester);
    expect(find.text('Add your clips'), findsOneWidget);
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
