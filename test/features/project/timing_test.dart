import 'package:flutter_test/flutter_test.dart';
import 'package:tiktokeditor/features/project/models/edit_plan.dart';
import 'package:tiktokeditor/features/project/models/segment.dart';
import 'package:tiktokeditor/features/project/timing/captions.dart';
import 'package:tiktokeditor/features/project/timing/shots.dart';
import 'package:tiktokeditor/features/project/timing/sound.dart';

void main() {
  test('plan drops shots outside the loaded clips and clamps the rest', () {
    final plan = EditPlan.fromJson(
      {
        'title': {'brand': ' A ', 'product': 'B', 'ingredients': 3},
        'shots': [
          {'clip': 1, 'start': -2, 'end': 99},
          {'clip': 0, 'start': 0, 'end': 2},
          {'clip': 3, 'start': 0, 'end': 2},
          {'clip': 2, 'start': 3, 'end': 1},
          'nonsense',
        ],
        'spoken_lines': ['Hello', '', 4],
      },
      [10, 5],
      'Hello',
    );
    expect(plan.segments, hasLength(1));
    expect(plan.segments.single.start, 0);
    expect(plan.segments.single.end, 10);
    expect(plan.title.brand, 'A');
    expect(plan.title.ingredients, '');
    expect(plan.captionLines, ['Hello']);
  });

  test('a line the AI repeats is kept once unless the script repeats it', () {
    EditPlan read(String script) => EditPlan.fromJson(
      {
        'shots': [
          for (var line = 1; line <= 4; line++)
            {'clip': 1, 'line': line, 'start': line, 'end': line + 1},
        ],
        'spoken_lines': ['Eto oh.', '', 'I-check mo.', 'I-check mo.'],
      },
      [10],
      script,
    );
    final once = read('Eto oh.\nI-check mo.');
    expect(once.captionLines, ['Eto oh.', 'I-check mo.']);
    // Shots still point at their own line after one is dropped.
    expect(once.shotLines, [1, 0, 2, 2]);
    final twice = read('Eto oh. I-check mo. I-check mo.');
    expect(twice.captionLines, ['Eto oh.', 'I-check mo.', 'I-check mo.']);
    expect(twice.shotLines, [1, 0, 2, 3]);
  });

  test('fit trims long edits and extends short ones inside the footage', () {
    const shots = [
      Segment(media: 0, start: 2, end: 4),
      Segment(media: 1, start: 0, end: 2),
    ];
    expect(totalLength(fitSegments(shots, [10, 3], 2)), closeTo(2, 0.01));
    final longer = fitSegments(shots, [10, 3], 9);
    expect(totalLength(longer), closeTo(9, 0.02));
    expect(longer[1].end, lessThanOrEqualTo(3));
    // Only 13 seconds of footage exist.
    expect(totalLength(fitSegments(shots, [10, 3], 60)), closeTo(13, 0.02));
  });

  test('voice detection keeps short gaps and splits long pauses', () {
    final loud = [0.0, 1.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0];
    final ranges = voicedRanges(loud, 0.1);
    expect(ranges, hasLength(2));
    expect(ranges.first.$1, closeTo(0.1, 1e-9));
    expect(ranges.last.$2, closeTo(0.9, 1e-9));
    expect(voicedRanges([0, 0], 0.1), isEmpty);
  });

  test('captions stay short, ordered and inside the speech', () {
    final cues = buildCaptions(
      ['Kung naghahanap ka ng vitamin C na chewable', 'eto oh'],
      [(1, 3), (5, 7)],
    );
    final words = cues.expand((c) => c.words).toList();
    expect(words, hasLength(10));
    expect(cues.every((c) => c.words.length <= 4), isTrue);
    expect(words.first.start, 1);
    expect(words.last.end, closeTo(7, 1e-6));
    for (var i = 1; i < words.length; i++) {
      expect(words[i].start, greaterThanOrEqualTo(words[i - 1].start));
    }
    expect(buildCaptions(['hi'], []), isEmpty);
    final split = buildCaptions(['sixty tablets isang box'], [(0, 5)]);
    expect(split.map((c) => c.words.length), [2, 2]);
    expect(buildCaptions(['Isang box. Eto oh.'], [(0, 5)]), hasLength(2));
  });

  test('reports caption words the script does not contain', () {
    const script = 'VO: May vitamin C, at niacinamide.';
    expect(wordsNotInScript(script, ['May vitamin C at niacinamide']), isEmpty);
    expect(wordsNotInScript(script, ['May vitamin C cures']), ['cures']);
  });

  test('a sentence after a pause does not start before it', () {
    final cues = buildCaptions(['aaaa bbbb', 'cccc dddd'], [(0, 2.05), (5, 7)]);
    expect(cues.last.start, 5);
    for (final w in cues.expand((c) => c.words)) {
      expect(w.end, greaterThanOrEqualTo(w.start));
    }
  });

  test('timeline sound follows the shots without drifting', () {
    const shots = [
      Segment(media: 0, start: 0.1, end: 0.33),
      Segment(media: 1, start: 0, end: 0.27),
    ];
    final loud = timelineLoudness(shots, [
      [1, 2, 3, 4],
      [9],
    ], 0.1);
    expect(loud, [2, 3, 4, 9, 0]);
  });

  test('a sentence starts at a nearby pause', () {
    // By word length alone the second sentence would start at 2.75.
    final cues = buildCaptions(
      ['aaaa bbbb', 'cccc dddd'],
      [(0, 2), (2.5, 5.5)],
    );
    expect(lineStarts(['aaaa bbbb', 'cccc dddd'], cues), [0, 2.5]);
  });

  test('lines find their pauses even after a line of long words', () {
    // Speech ranges and true line starts from a real Taglish voiceover.
    const lines = [
      'Kung mahilig ka sa sabon na maraming ingredients, eto oh.',
      'Ito yung Gluta Fairy six in one soap.',
      'May glutathione, collagen, niacinamide, salicylic acid, lactic acid, '
          'at arbutin.',
      'Nasa likod yung ingredients at how to use.',
      'May salicylic acid siya, kaya mag-sunscreen ka sa araw.',
      'Nasa basket sa baba kung gusto mo i-check.',
    ];
    const voiced = [
      (0.1, 2.6), (2.9, 3.3), (4.2, 6.3), (7.1, 11.6), (11.8, 13.5), //
      (14.1, 16.4), (16.9, 18.3), (18.6, 20.1), (20.8, 22.7),
    ];
    const spoken = [0.07, 4.16, 7.12, 14.08, 16.88, 20.72];
    final starts = lineStarts(lines, buildCaptions(lines, voiced));
    for (var i = 0; i < lines.length; i++) {
      expect(starts[i], closeTo(spoken[i], 0.15), reason: 'line ${i + 1}');
    }
  });

  test('long voids are shortened without touching speech', () {
    const voiced = [(1.0, 3.0), (3.9, 5.0), (5.3, 7.0)];
    final kept = withoutVoids(voiced, 9);
    for (final (start, end) in voiced) {
      expect(
        kept.where((k) => k.$1 < start && k.$2 > end),
        hasLength(1),
        reason: '$start-$end stays whole, with room around it',
      );
    }
    // The 0.9s void becomes 0.4s; the natural 0.3s breath is left alone.
    expect(kept, hasLength(2));
    expect(kept[0].$2 - 3.0 + 3.9 - kept[1].$1, closeTo(0.4, 1e-9));
    expect(kept.first.$1, closeTo(0.8, 1e-9));
    expect(kept.last.$2, closeTo(7.2, 1e-9));
    expect(kept.last.$2 - kept.last.$1 + kept[0].$2 - kept[0].$1, lessThan(6));
  });

  test('a voice with no clear speech is left whole', () {
    expect(withoutVoids([], 9), [(0.0, 9.0)]);
    expect(withoutVoids([(0.0, 9.0)], 9), [(0.0, 9.0)]);
  });

  test('cuts land where each line starts', () {
    const shots = [
      Segment(media: 0, start: 0, end: 1),
      Segment(media: 0, start: 10, end: 11),
      Segment(media: 0, start: 20, end: 29),
    ];
    final cut = alignToLines(shots, [1, 2, 2], [0, 4], [100], 10);
    expect(cut.first.length, closeTo(4, 0.02));
    expect(totalLength(cut), closeTo(10, 0.02));
    // Unusable line numbers still give a full-length edit.
    for (final bad in [
      [2, 1, 2],
      [0, 0, 0],
      [1, 2, 9],
    ]) {
      final fitted = alignToLines(shots, bad, [0, 4], [100], 10);
      expect(totalLength(fitted), closeTo(10, 0.02));
    }
  });

  test('long titles break between items, near the middle', () {
    expect(splitInTwo('LACTIC ACID • ARBUTIN • COLLAGEN'), [
      'LACTIC ACID',
      'ARBUTIN • COLLAGEN',
    ]);
    expect(splitInTwo('DHA WITH BLUEBERRY'), ['DHA WITH', 'BLUEBERRY']);
    expect(splitInTwo('SOAP'), ['SOAP']);
  });

  test('a label stays up for every shot of its line, and no other', () {
    const shots = [
      Segment(media: 0, start: 0, end: 2),
      Segment(media: 0, start: 5, end: 8, line: 1),
      Segment(media: 1, start: 0, end: 1, line: 1),
      Segment(media: 0, start: 9, end: 13, line: 2),
      Segment(media: 0, start: 20, end: 21, line: 9),
    ];
    final labels = shotLabels(['Something yellow', 'Blue'], shots);
    expect(
      [
        for (final l in labels)
          (l.words.map((w) => w.text).join(' '), l.start, l.end),
      ],
      [('Something yellow', 2, 6), ('Blue', 6, 10)],
    );
  });

  test('a faster shot is shorter and reads its clip faster', () {
    const shots = [
      Segment(media: 0, start: 1, end: 5, speed: 2, line: 1),
      Segment(media: 0, start: 0, end: 1, line: 2),
    ];
    expect(shots.first.length, 2);
    expect(shots.first.sourceAt(1), 3);
    expect(shots.first.copyWith(end: 4).speed, 2);
    expect(totalLength(shots), 3);
    expect(shotAt(shots, 2.5), (1, 2.0));
    expect(shotLabels(['White', 'Blue'], shots).first.end, 2);
    // Second by second loudness: 1 at 1s, 2 at 2s and so on.
    final heard = timelineLoudness(shots, [
      [0, 1, 2, 3, 4, 5],
    ], 1);
    expect(heard, [1, 3, 0]);
  });
}
