import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiktokeditor/config/video_styles.dart';
import 'package:tiktokeditor/features/ai/notifier.dart';
import 'package:tiktokeditor/features/project/models/media_item.dart';
import 'package:tiktokeditor/features/project/notifier.dart';
import 'package:tiktokeditor/features/project/state.dart';
import 'package:tiktokeditor/features/styles/notifier.dart';
import 'package:tiktokeditor/services/api.dart';

MediaItem clip(double seconds, {bool speech = true}) => MediaItem(
  name: 'c.mp4',
  duration: seconds,
  loudness: [
    for (var i = 0; i < seconds * 20; i++)
      speech && i % 20 > 5 ? 0.2 : 0.015 + 0.01 * (i % 2),
  ],
  handle: Object(),
);

void main() {
  late ProviderContainer container;
  late ProviderSubscription<ProjectState> open;
  late ProjectNotifier c;
  ProjectState now() => container.read(projectProvider(1));
  String? missing() => now().missing(container.read(aiProvider));
  late Map<String, dynamic> plan;
  Object? failure;
  late List<(String, Object?)> calls;
  late Map<String, dynamic> suggestion;

  setUp(() async {
    failure = null;
    calls = [];
    suggestion = {'style': 'swelas', 'reason': 'One jar.', 'draft': null};
    plan = {
      'title': {'brand': 'A', 'product': 'B', 'ingredients': ''},
      'shots': [
        {'clip': 1, 'start': 0, 'end': 3},
        {'clip': 2, 'start': 1, 'end': 4},
      ],
      'spoken_lines': ['May vitamin C'],
      'warnings': [],
    };
    Future<dynamic> api(String path, [Object? body]) async {
      calls.add((path, body));
      if (path == '/api/providers') {
        return [
          {'id': 'claude', 'label': 'Claude', 'ready': false, 'note': 'no'},
          {'id': 'codex', 'label': 'Codex', 'ready': true},
        ];
      }
      if (path == '/api/check') {
        return [
          {'level': 'BLOCK', 'found': 'Cure', 'why': 'w'},
          {'level': 'BLOCK', 'found': 'cure', 'why': 'w'},
        ];
      }
      if (failure != null) throw failure!;
      if (path == '/api/suggest') return suggestion;
      if (path == '/api/styles') {
        return body ?? (throw 'not asked here');
      }
      return plan;
    }

    container = ProviderContainer.test(
      overrides: [apiProvider.overrideWithValue(api)],
    );
    // An open tab does this in the app: it keeps the project alive.
    open = container.listen(projectProvider(1), (_, _) {});
    c = container.read(projectProvider(1).notifier);
    await container.read(aiProvider.notifier).load();
    await c.addMedia([
      () async => clip(10),
      () async => clip(5),
    ], asVoice: false);
    c.setScript('May vitamin C');
  });

  test('picks an AI that is ready and says what is missing', () {
    expect(container.read(aiProvider).optionId, 'codex');
    expect(missing(), isNull);
    c.setScript(' ');
    expect(missing(), 'Add your script');
  });

  test('the chosen skill is used for the plan and the rule check', () async {
    c.chooseStyle(styleById('swelas')!);
    await c.start();
    final shots = now().edit.segments;
    calls.clear();
    c.chooseStyle(styleById('lucky7bodega')!);
    expect(now().edit.segments, same(shots));
    expect(now().needsRecut, isTrue);
    await c.start();
    expect(now().needsRecut, isFalse);
    expect(calls.map((x) => x.$1), containsAll(['/api/plan', '/api/check']));
    for (final (_, body) in calls) {
      expect((body as Map)['style'], 'lucky7bodega');
    }
  });

  test('Start builds the timeline, captions and checks', () async {
    await c.start();
    expect(now().error, isNull);
    expect(now().edit.duration, 6);
    expect(now().edit.cues.single.words, hasLength(3));
    expect(now().notes, isEmpty);
    expect(now().ruleHits, hasLength(1));
  });

  test('without any speech, Start paces the captions for reading', () async {
    c.removeClip(1);
    c.removeClip(0);
    await c.addMedia([
      () async => clip(60, speech: false),
      () async => clip(60, speech: false),
    ], asVoice: false);
    plan['spoken_lines'] = [List.filled(23, 'vitamin').join(' ')];
    await c.start();
    expect(now().edit.duration, closeTo(10, 0.02));
    expect(now().edit.cues.last.end, closeTo(10, 0.02));
    expect(now().notes.first, contains('No speech'));
  });

  test('Start fits the shots to the voiceover', () async {
    await c.addMedia([() async => clip(9)], asVoice: true);
    await c.start();
    expect(now().edit.clipsLength, closeTo(9, 0.02));
  });

  test('a failed Start keeps the current edit', () async {
    await c.start();
    failure = 'boom';
    await c.start();
    expect(now().error, 'boom');
    expect(now().edit.segments, hasLength(2));
    expect(now().busy, isNull);
  });

  test('warns when captions differ from the script', () async {
    plan['spoken_lines'] = ['May vitamin C cures'];
    await c.start();
    expect(now().notes.single, contains('cures'));
  });

  test('one bad file does not lose the good ones', () async {
    await c.addMedia([
      () async => throw 'bad.mov cannot be read',
      () async => clip(2),
    ], asVoice: false);
    expect(now().edit.clips, hasLength(3));
    expect(now().error, contains('bad.mov'));
  });

  test('split, move, trim, delete and undo', () async {
    await c.start();
    c.splitAt(1);
    expect(now().edit.segments, hasLength(3));
    expect(now().edit.duration, 6);
    c.splitAt(1.1);
    expect(
      now().edit.segments,
      hasLength(3),
      reason: 'piece would be too short',
    );
    c.moveSelected(1);
    expect(now().edit.segments.last.end, 3);
    c.beginEdit();
    c.trim(2, 99, left: false);
    expect(now().edit.segments.last.end, 10);
    c.trim(2, 99, left: true);
    expect(now().edit.segments.last.length, closeTo(0.4, 1e-9));
    c.undo();
    expect(now().edit.segments.last.end, 3);
    c.select(0);
    c.deleteSelected();
    expect(now().edit.segments, hasLength(2));
    c.undo();
    expect(now().edit.segments, hasLength(3));
  });

  test('speed shortens a shot, survives edits and can be undone', () async {
    await c.start();
    c.setSpeed(2);
    expect(now().edit.duration, 6, reason: 'no shot chosen');
    c.select(0);
    c.setSpeed(2);
    expect(now().edit.duration, 4.5);
    expect(now().selected, 0);
    c.splitAt(1);
    expect(now().edit.segments[0].end, 2);
    expect(now().edit.segments[1].start, 2);
    expect(now().edit.segments[1].speed, 2);
    c.undo();
    c.beginEdit();
    c.trim(0, 1, left: false);
    expect(now().edit.segments[0].end, 5, reason: '1s on screen is 2s of clip');
    c.trim(0, -99, left: false);
    expect(now().edit.segments[0].length, closeTo(0.4, 1e-9));
    c.undo();
    c.undo();
    expect(now().edit.duration, 6);
  });

  test('speed leaves a shot alone when it would get too short', () async {
    await c.start();
    c.beginEdit();
    c.trim(0, -2.5, left: false);
    final steps = now().undoSteps.length;
    c.select(0);
    c.setSpeed(2);
    expect(now().edit.segments[0].speed, 1);
    c.setSpeed(1);
    expect(now().undoSteps, hasLength(steps));
  });

  test('removing a clip removes its shots and renumbers the rest', () async {
    await c.start();
    c.removeClip(0);
    expect(now().edit.segments.single.media, 0);
    expect(now().edit.segments.single.start, 1);
    expect(now().canUndo, isFalse);
  });

  test('taking back a change after Start restores the earlier cut', () async {
    await c.start();
    final first = now().edit.segments;
    await c.start();
    expect(now().canUndo, isTrue);
    c.undo();
    expect(now().edit.segments, same(first));
    expect(now().canUndo, isFalse);
  });

  test('any change to the video clears where it was saved', () async {
    await c.start();
    c.setSaved('x.mp4');
    c.setScript('May vitamin C po');
    expect(now().saved, 'x.mp4', reason: 'the script is not in the video');
    c.setLines('May vitamin C po');
    expect(now().saved, isNull);
  });

  test('progress messages do not work the captions out again', () async {
    await c.start();
    final cues = now().edit.cues;
    c.setBusy('Exporting 10%');
    expect(now().edit.cues, same(cues));
  });

  test('a slow older rule check does not replace a newer one', () async {
    final first = c.checkRules();
    c.setLines('changed');
    calls.clear();
    await Future.wait([first, c.checkRules()]);
    expect(calls, hasLength(1));
    expect(now().ruleHits, hasLength(1));
  });

  test('work that ends after the project was closed is dropped', () async {
    final late = Completer<MediaItem>();
    final loading = c.addMedia([() => late.future], asVoice: false);
    open.close();
    await container.pump();
    late.complete(clip(3));
    await loading;
    await c.checkRules();
    c.setError('late');
    expect(now().edit.clips, isEmpty);
    expect(now().error, isNull);
  });

  test('when no shots fit, the reason from the AI is shown', () async {
    plan['shots'] = [];
    plan['warnings'] = ['The clips show soap, not gummies.', 'Check the dose.'];
    await c.start();
    expect(
      now().error,
      'The AI found no usable shots. '
      'The clips show soap, not gummies. Check the dose.',
    );
    expect(now().busy, isNull);

    plan['warnings'] = [];
    await c.start();
    expect(now().error, 'The AI found no usable shots. Try again.');
  });

  group('suggesting a style', () {
    List<String> asked() => [
      for (final (path, _) in calls)
        if (path != '/api/check' && path != '/api/providers') path,
    ];
    Map<String, dynamic> body(String path) =>
        calls.lastWhere((x) => x.$1 == path).$2! as Map<String, dynamic>;
    final draft = {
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
    };

    test('Start suggests once, then plans in that style', () async {
      c.setRequest('Soap demo');
      await c.start();
      expect(asked(), ['/api/suggest', '/api/plan']);
      expect(body('/api/suggest')['request'], 'Soap demo');
      expect(body('/api/plan')['style'], 'swelas');
      expect(body('/api/plan')['request'], 'Soap demo');
      expect(now().styleReason, 'One jar.');
      calls.clear();
      await c.start();
      expect(asked(), ['/api/plan']);
      c.setRequest('Gift video');
      calls.clear();
      await c.start();
      expect(asked(), ['/api/suggest', '/api/plan']);
    });

    test('a style chosen by hand is never replaced by Start', () async {
      c.chooseStyle(defaultStyle);
      c.setRequest('Soap demo');
      await c.start();
      expect(asked(), ['/api/plan']);
      expect(now().style, defaultStyle);
      await c.suggestStyle();
      expect(now().style.id, 'swelas', reason: 'asked for it');
    });

    test('works without a script and leaves the timeline alone', () async {
      c.setScript('');
      await c.suggestStyle();
      expect(now().style.id, 'swelas');
      expect(now().busy, isNull);
      expect(asked(), ['/api/suggest']);
    });

    test('a failed suggestion stops Start and says why', () async {
      failure = 'boom';
      await c.start();
      expect(asked(), ['/api/suggest']);
      expect(now().error, 'boom');
      expect(now().busy, isNull);
      expect(now().styleReason, isNull);
    });

    test('examples are sent apart from the clips, up to the limit', () async {
      await c.addExamples([
        for (var i = 0; i < maxExamples + 1; i++) () async => clip(3),
      ]);
      expect(now().examples, hasLength(maxExamples));
      expect(now().error, contains('$maxExamples'));
      expect(now().edit.clips, hasLength(2));
      c.removeExample(0);
      await c.suggestStyle();
      expect(body('/api/suggest')['examples'], hasLength(maxExamples - 1));
      expect(body('/api/suggest')['clips'], hasLength(2));
    });

    test('a drafted style waits for a review, then is used', () async {
      suggestion = {'style': 'new', 'reason': 'Slow.', 'draft': draft};
      await c.addExamples([() async => clip(3)]);
      await c.start();
      expect(asked(), ['/api/suggest']);
      expect(now().draft, draft);
      expect(missing(), 'Review the new style');
      expect(now().status(container.read(aiProvider)), ProjectStatus.review);
      expect(await c.saveStyle({...draft, 'id': 'my-desk'}), isNull);
      expect(now().draft, isNull);
      expect(now().style.id, 'my-desk');
      expect(
        [for (final s in container.read(stylesProvider)) s.id],
        [for (final s in videoStyles) s.id, 'my-desk'],
      );
      calls.clear();
      await c.start();
      expect(asked(), ['/api/plan']);
    });

    test('a style that cannot be saved stays for another try', () async {
      suggestion = {'style': 'new', 'reason': 'Slow.', 'draft': draft};
      await c.suggestStyle(learn: true);
      expect(body('/api/suggest')['learn'], isTrue);
      failure = 'There is already a style called desk-tour.';
      expect(await c.saveStyle(draft), contains('already'));
      expect(now().draft, draft);
      c.discardStyle();
      failure = null;
      expect(missing(), isNull);
      calls.clear();
      await c.start();
      expect(asked(), ['/api/plan'], reason: 'would draft it again');
    });
  });

  group('color exchange', () {
    List<(String, double, double)> labels() => [
      for (final l in now().edit.cuesFor(now().style))
        (l.words.map((w) => w.text).join(' '), l.start, l.end),
    ];

    setUp(() {
      c.chooseStyle(styleById('color-exchange')!);
      c.setScript('Something yellow\nSomething blue');
      plan['spoken_lines'] = ['Something yellow', 'Something blue'];
      plan['shots'] = [
        {'line': 1, 'clip': 1, 'start': 0, 'end': 5},
        {'line': 2, 'clip': 2, 'start': 1, 'end': 4},
      ];
    });

    for (final speech in [true, false]) {
      test('labels follow the shots, clip noise: $speech', () async {
        c.removeClip(1);
        c.removeClip(0);
        await c.addMedia([
          () async => clip(10, speech: speech),
          () async => clip(5, speech: speech),
        ], asVoice: false);
        await c.start();
        expect(labels(), [
          ('Something yellow', 0, 5),
          ('Something blue', 5, 8),
        ]);
        expect(now().notes, isEmpty);
      });
    }

    test('labels stay with their shots through every change', () async {
      await c.start();
      c.splitAt(2);
      expect(labels().first, ('Something yellow', 0, 5));
      c.beginEdit();
      c.trim(0, -1, left: false);
      expect(labels().first, ('Something yellow', 0, 4));
      c.removeClip(0);
      expect(labels(), [('Something blue', 0, 3)]);
    });

    test('other styles still time captions to the sound', () async {
      await c.start();
      expect(now().edit.cuesFor(styleById('swelas')!), same(now().edit.cues));
    });
  });
}
