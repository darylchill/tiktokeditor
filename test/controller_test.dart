import 'package:flutter_test/flutter_test.dart';
import 'package:tiktokeditor/src/controller.dart';
import 'package:tiktokeditor/src/styles.dart';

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
  late EditorController c;
  late Map<String, dynamic> plan;
  Object? failure;
  late List<(String, Object?)> calls;

  setUp(() async {
    failure = null;
    calls = [];
    plan = {
      'title': {'brand': 'A', 'product': 'B', 'ingredients': ''},
      'shots': [
        {'clip': 1, 'start': 0, 'end': 3},
        {'clip': 2, 'start': 1, 'end': 4},
      ],
      'spoken_lines': ['May vitamin C'],
      'warnings': [],
    };
    c = EditorController((path, [body]) async {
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
      return plan;
    });
    await c.loadProviders();
    await c.addMedia([
      () async => clip(10),
      () async => clip(5),
    ], asVoice: false);
    c.script = 'May vitamin C';
  });
  tearDown(() => c.dispose());

  test('picks an AI that is ready and says what is missing', () {
    expect(c.providerId, 'codex');
    expect(c.missing, isNull);
    c.script = ' ';
    expect(c.missing, 'Add your script');
  });

  test('the chosen skill is used for the plan and the rule check', () async {
    expect(c.style.id, 'swelas');
    await c.start();
    final shots = c.segments;
    calls.clear();
    c.chooseStyle(styleById('lucky7bodega')!);
    expect(c.segments, same(shots));
    expect(c.needsRecut, isTrue);
    await c.start();
    expect(c.needsRecut, isFalse);
    expect(calls.map((x) => x.$1), containsAll(['/api/plan', '/api/check']));
    for (final (_, body) in calls) {
      expect((body as Map)['style'], 'lucky7bodega');
    }
  });

  test('Start builds the timeline, captions and checks', () async {
    await c.start();
    expect(c.error, isNull);
    expect(c.duration, 6);
    expect(c.cues.single.words, hasLength(3));
    expect(c.notes, isEmpty);
    expect(c.ruleHits, hasLength(1));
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
    expect(c.duration, closeTo(10, 0.02));
    expect(c.cues.last.end, closeTo(10, 0.02));
    expect(c.notes.first, contains('No speech'));
  });

  test('Start fits the shots to the voiceover', () async {
    await c.addMedia([() async => clip(9)], asVoice: true);
    await c.start();
    expect(c.clipsLength, closeTo(9, 0.02));
  });

  test('a failed Start keeps the current edit', () async {
    await c.start();
    failure = 'boom';
    await c.start();
    expect(c.error, 'boom');
    expect(c.segments, hasLength(2));
    expect(c.busy, isNull);
  });

  test('warns when captions differ from the script', () async {
    plan['spoken_lines'] = ['May vitamin C cures'];
    await c.start();
    expect(c.notes.single, contains('cures'));
  });

  test('one bad file does not lose the good ones', () async {
    await c.addMedia([
      () async => throw 'bad.mov cannot be read',
      () async => clip(2),
    ], asVoice: false);
    expect(c.clips, hasLength(3));
    expect(c.error, contains('bad.mov'));
  });

  test('split, move, trim, delete and undo', () async {
    await c.start();
    c.splitAt(1);
    expect(c.segments, hasLength(3));
    expect(c.duration, 6);
    c.splitAt(1.1);
    expect(c.segments, hasLength(3), reason: 'piece would be too short');
    c.moveSelected(1);
    expect(c.segments.last.end, 3);
    c.beginEdit();
    c.trim(2, 99, left: false);
    expect(c.segments.last.end, 10);
    c.trim(2, 99, left: true);
    expect(c.segments.last.length, closeTo(0.4, 1e-9));
    c.undo();
    expect(c.segments.last.end, 3);
    c.select(0);
    c.deleteSelected();
    expect(c.segments, hasLength(2));
    c.undo();
    expect(c.segments, hasLength(3));
  });

  test('removing a clip removes its shots and renumbers the rest', () async {
    await c.start();
    c.removeClip(0);
    expect(c.segments.single.media, 0);
    expect(c.segments.single.start, 1);
    expect(c.canUndo, isFalse);
  });
}
