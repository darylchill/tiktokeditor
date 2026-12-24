/// Pure edit logic: no Flutter or browser imports, so it is unit-testable.
library;

import 'dart:math';

const minSegmentSeconds = 0.4;

/// A piece of one source clip placed on the timeline.
class Segment {
  const Segment({required this.media, required this.start, required this.end});

  /// Index into the loaded media list.
  final int media;
  final double start;
  final double end;

  double get length => end - start;

  Segment copyWith({double? start, double? end}) =>
      Segment(media: media, start: start ?? this.start, end: end ?? this.end);
}

class TitleText {
  const TitleText({this.brand = '', this.product = '', this.ingredients = ''});

  final String brand;
  final String product;
  final String ingredients;

  bool get isEmpty => brand.isEmpty && product.isEmpty && ingredients.isEmpty;
}

class EditPlan {
  const EditPlan({
    required this.title,
    required this.segments,
    required this.shotLines,
    required this.captionLines,
    required this.warnings,
  });

  final TitleText title;
  final List<Segment> segments;

  /// The spoken line each segment illustrates, from 1. 0 when unknown.
  final List<int> shotLines;
  final List<String> captionLines;
  final List<String> warnings;

  /// Reads an AI reply. Anything out of range is clamped or dropped, because
  /// the reply is untrusted and must never point outside the loaded clips.
  factory EditPlan.fromJson(
    Map<String, dynamic> json,
    List<double> durations,
    String script,
  ) {
    String text(Object? value) => value is String ? value.trim() : '';
    List<String> texts(Object? value) => value is List
        ? [
            for (final v in value)
              if (text(v).isNotEmpty) text(v),
          ]
        : [];

    // AIs sometimes return a line twice. Extra copies would caption words the
    // voice never says, so only as many as the script holds are kept.
    // Two spaces between words let back-to-back copies both be counted.
    final said = ' ${_tokens(script).join('  ')} ';
    final lines = <String>[];
    final counts = <String, int>{};
    final newNumbers = <int>[];
    final spoken = json['spoken_lines'];
    for (final value in spoken is List ? spoken : const []) {
      final line = text(value), key = ' ${_tokens(line).join('  ')} ';
      if (line.isEmpty) {
        newNumbers.add(0);
        continue;
      }
      final used = counts[key] ?? 0;
      if (used == 0 || used < key.allMatches(said).length) {
        lines.add(line);
        counts[key] = used + 1;
        newNumbers.add(lines.length);
      } else {
        newNumbers.add(lines.lastIndexOf(line) + 1);
      }
    }

    final segments = <Segment>[];
    final shotLines = <int>[];
    final shots = json['shots'];
    if (shots is List) {
      for (final shot in shots) {
        if (shot is! Map) continue;
        final media = shot['clip'], start = shot['start'], end = shot['end'];
        if (media is! num || start is! num || end is! num) continue;
        // Clips are numbered from 1 in the prompt.
        final index = media.toInt() - 1;
        if (index < 0 || index >= durations.length) continue;
        final from = start.toDouble().clamp(0.0, durations[index]);
        final to = end.toDouble().clamp(0.0, durations[index]);
        if (to - from < minSegmentSeconds) continue;
        segments.add(Segment(media: index, start: from, end: to));
        final line = shot['line'];
        final number = line is num ? line.toInt() : 0;
        shotLines.add(
          number > 0 && number <= newNumbers.length
              ? newNumbers[number - 1]
              : 0,
        );
      }
    }
    final title = json['title'];
    return EditPlan(
      title: title is Map
          ? TitleText(
              brand: text(title['brand']),
              product: text(title['product']),
              ingredients: text(title['ingredients']),
            )
          : const TitleText(),
      segments: segments,
      shotLines: shotLines,
      captionLines: lines,
      warnings: texts(json['warnings']),
    );
  }
}

double totalLength(List<Segment> segments) =>
    segments.fold(0.0, (sum, s) => sum + s.length);

/// Stretches or trims [segments] towards [target] seconds without leaving the
/// source clips. May still fall short when there is not enough footage.
List<Segment> fitSegments(
  List<Segment> segments,
  List<double> durations,
  double target,
) {
  if (segments.isEmpty || target <= 0) return segments;
  final total = totalLength(segments);
  if (total > target) {
    final scale = target / total;
    return [
      for (final s in segments)
        s.copyWith(end: s.start + max(minSegmentSeconds, s.length * scale)),
    ];
  }
  final result = [...segments];
  var missing = target - total;
  // Share the gap across shots, repeating while some still have spare footage.
  for (var pass = 0; pass < 8 && missing > 0.01; pass++) {
    final room = [
      for (final s in result) (durations[s.media] - s.end) + s.start,
    ];
    final open = room.where((r) => r > 0.01).length;
    if (open == 0) break;
    final share = missing / open;
    for (var i = 0; i < result.length; i++) {
      final s = result[i];
      final after = min(share, durations[s.media] - s.end);
      final before = min(share - after, s.start);
      result[i] = s.copyWith(start: s.start - before, end: s.end + after);
      missing -= after + before;
    }
  }
  return result;
}

class TimedWord {
  const TimedWord(this.text, this.start, this.end);

  final String text;
  final double start;
  final double end;
}

/// One caption shown on screen, with a time for each word's highlight.
class CaptionCue {
  const CaptionCue(this.words);

  final List<TimedWord> words;

  double get start => words.first.start;
  double get end => words.last.end;
}

/// Finds where someone is speaking, from evenly spaced loudness values. Empty
/// when there is only steady background noise, which never gets much louder
/// than its own quiet moments.
List<(double, double)> voicedRanges(List<double> loudness, double step) {
  if (loudness.isEmpty) return [];
  final peak = loudness.reduce(max);
  if (peak <= 0) return [];
  final sorted = [...loudness]..sort();
  final quiet = sorted[(sorted.length - 1) ~/ 10];
  final loud = sorted[(sorted.length - 1) * 95 ~/ 100];
  if (loud < quiet * 4) return [];
  final threshold = max(peak * 0.08, quiet * 2);
  final ranges = <(double, double)>[];
  for (var i = 0; i < loudness.length; i++) {
    if (loudness[i] < threshold) continue;
    final start = i * step, end = (i + 1) * step;
    // Gaps under 0.25s are normal inside a sentence.
    if (ranges.isNotEmpty && start - ranges.last.$2 < 0.25) {
      ranges[ranges.length - 1] = (ranges.last.$1, end);
    } else {
      ranges.add((start, end));
    }
  }
  return ranges;
}

/// The parts of a voice recording to keep so the talking sounds continuous.
/// Voids over 0.4s shrink to 0.4s, matching the skill, by cutting the middle:
/// the room left around speech protects quiet word endings and starts.
List<(double, double)> withoutVoids(
  List<(double, double)> voiced,
  double duration,
) {
  const side = 0.2;
  final kept = <(double, double)>[];
  for (final (start, end) in voiced) {
    final from = max(0.0, start - side), to = min(duration, end + side);
    if (kept.isNotEmpty && from <= kept.last.$2) {
      kept.last = (kept.last.$1, to);
    } else {
      kept.add((from, to));
    }
  }
  return kept.isEmpty ? [(0, duration)] : kept;
}

/// A comfortable length for reading [lines] on screen without a voice.
double readingSeconds(List<String> lines) => max(
  5,
  lines.expand((l) => l.split(RegExp(r'\s+'))).where((w) => w != '').length /
      2.3,
);

/// Splits one sentence into short captions.
List<List<String>> _chunks(String sentence, int maxWords, int maxChars) {
  final chunks = <List<String>>[[]];
  for (final word in sentence.split(RegExp(r'\s+')).where((w) => w != '')) {
    final chunk = chunks.last;
    final chars = chunk.fold(0, (n, w) => n + w.length + 1) + word.length;
    if (chunk.isNotEmpty && (chunk.length >= maxWords || chars > maxChars)) {
      chunks.add([word]);
    } else {
      chunk.add(word);
    }
  }
  // Avoid leaving one word alone at the end of a sentence.
  if (chunks.length > 1 && chunks.last.length == 1) {
    final previous = chunks[chunks.length - 2];
    if (previous.length > 2) chunks.last.insert(0, previous.removeLast());
  }
  return chunks;
}

/// Where each sentence starts, then the end, in seconds of speech with the
/// pauses left out. Weighs all sentences and pauses together: a good match
/// uses long pauses and keeps the speaking pace even. Sentences that run
/// together without a pause share the time between them by [weights].
List<double> _sentenceStarts(
  List<double> weights,
  List<(double, double)> voiced,
  double speech,
) {
  // Every place a sentence may start: the beginning, each pause, the end.
  final spots = [(at: 0.0, pause: 0.0)];
  for (var i = 1; i < voiced.length; i++) {
    final (start, end) = voiced[i - 1];
    spots.add((
      at: spots.last.at + end - start,
      pause: min(1.0, voiced[i].$1 - end),
    ));
  }
  spots.add((at: speech, pause: 0.0));

  final count = weights.length;
  final done = [0.0];
  for (final w in weights) {
    done.add(done.last + w);
  }
  final pace = speech / done.last;

  // cost[i][p]: the best match with sentence i starting at spot p.
  final cost = [
    for (var i = 0; i <= count; i++) List.filled(spots.length, double.infinity),
  ];
  final from = [
    for (var i = 0; i <= count; i++) List.filled(spots.length, (0, 0)),
  ];
  cost[0][0] = 0;
  for (var i = 1; i <= count; i++) {
    for (var p = 1; p < spots.length; p++) {
      if ((i == count) != (p == spots.length - 1)) continue;
      for (var j = 0; j < i; j++) {
        for (var q = 0; q < p; q++) {
          if (cost[j][q] == double.infinity) continue;
          final length = spots[p].at - spots[q].at;
          final stretch = log(length / ((done[i] - done[j]) * pace));
          final total = cost[j][q] + stretch * stretch - spots[p].pause;
          if (total < cost[i][p]) {
            cost[i][p] = total;
            from[i][p] = (j, q);
          }
        }
      }
    }
  }

  final starts = List.filled(count + 1, 0.0);
  starts[count] = speech;
  var (i, p) = (count, spots.length - 1);
  while (i > 0) {
    final (j, q) = from[i][p];
    final length = spots[p].at - spots[q].at;
    for (var k = j; k < i; k++) {
      starts[k] =
          spots[q].at + length * (done[k] - done[j]) / (done[i] - done[j]);
    }
    (i, p) = (j, q);
  }
  return starts;
}

/// Spreads the words over [voiced] time, longer words taking longer. People
/// pause between sentences, so sentences start at pauses where they can.
List<CaptionCue> buildCaptions(
  List<String> lines,
  List<(double, double)> voiced, {
  int maxWords = 4,
  int maxChars = 22,
}) {
  final sentences = [
    for (final line in lines)
      for (final s in line.split(RegExp(r'(?<=[.!?])\s+')))
        if (s.trim().isNotEmpty) _chunks(s, maxWords, maxChars),
  ];
  final speech = voiced.fold(0.0, (sum, r) => sum + r.$2 - r.$1);
  if (sentences.isEmpty || speech <= 0) return [];

  double weight(String word) => word.length + 2.0;
  final weights = [
    for (final s in sentences)
      s.expand((c) => c).fold(0.0, (sum, w) => sum + weight(w)),
  ];

  // Seconds of speech, with the pauses left out.
  final starts = _sentenceStarts(weights, voiced, speech);

  // Converts seconds of speech into timeline time by skipping the pauses.
  double at(double spoken, {required bool ending}) {
    var left = spoken;
    for (final (start, end) in voiced) {
      final length = end - start;
      // A word starting as speech stops belongs after the pause.
      final cutoff = end == voiced.last.$2 ? 1e-6 : 0.15;
      if (left < length - cutoff || (ending && left <= length + 1e-6)) {
        return start + left;
      }
      left = max(0, left - length);
    }
    return voiced.last.$2;
  }

  final cues = <CaptionCue>[];
  for (final (i, sentence) in sentences.indexed) {
    final from = starts[i], length = starts[i + 1] - from;
    var done = 0.0;
    for (final chunk in sentence) {
      cues.add(
        CaptionCue([
          for (final word in chunk)
            () {
              final start = at(
                from + done / weights[i] * length,
                ending: false,
              );
              done += weight(word);
              final end = at(from + done / weights[i] * length, ending: true);
              return TimedWord(word, start, max(start, end));
            }(),
        ]),
      );
    }
  }
  return cues;
}

/// Breaks [text] near its middle, between "•" items if it has any.
List<String> splitInTwo(String text) {
  final breaks = (text.contains(' • ') ? ' • ' : ' ').allMatches(text);
  if (breaks.isEmpty) return [text];
  final middle = text.length / 2;
  final best = breaks.reduce(
    (a, b) => (a.start - middle).abs() <= (b.start - middle).abs() ? a : b,
  );
  return [text.substring(0, best.start), text.substring(best.end)];
}

/// When each of [lines] starts, given the captions built from them.
List<double> lineStarts(List<String> lines, List<CaptionCue> cues) {
  final words = cues.expand((c) => c.words).toList();
  final starts = <double>[];
  var index = 0;
  for (final line in lines) {
    if (index >= words.length) break;
    starts.add(words[index].start);
    index += line.split(RegExp(r'\s+')).where((w) => w != '').length;
  }
  return starts;
}

/// Times each shot to the line it illustrates. Falls back to [fitSegments]
/// when the AI's line numbers are missing or out of order.
List<Segment> alignToLines(
  List<Segment> segments,
  List<int> shotLines,
  List<double> starts,
  List<double> durations,
  double target,
) {
  var usable = shotLines.length == segments.length && segments.isNotEmpty;
  for (var i = 0; usable && i < shotLines.length; i++) {
    usable =
        shotLines[i] >= 1 &&
        shotLines[i] <= starts.length &&
        (i == 0 || shotLines[i] >= shotLines[i - 1]);
  }
  if (!usable) return fitSegments(segments, durations, target);
  final result = <Segment>[];
  var begins = 0.0;
  for (var i = 0; i < segments.length;) {
    var next = i + 1;
    while (next < segments.length && shotLines[next] == shotLines[i]) {
      next++;
    }
    final ends = next < segments.length ? starts[shotLines[next] - 1] : target;
    final group = fitSegments(
      segments.sublist(i, next),
      durations,
      max(minSegmentSeconds, ends - begins),
    );
    result.addAll(group);
    begins += totalLength(group);
    i = next;
  }
  return fitSegments(result, durations, target);
}

final _wordPattern = RegExp(r"[\p{L}\p{N}]+", unicode: true);

List<String> _tokens(String text) => [
  for (final m in _wordPattern.allMatches(text.toLowerCase())) m.group(0)!,
];

/// Words in [lines] that do not follow the script's own wording and order.
List<String> wordsNotInScript(String script, List<String> lines) {
  final source = _tokens(script);
  final extra = <String>[];
  var position = 0;
  for (final word in _tokens(lines.join(' '))) {
    final found = source.indexOf(word, position);
    if (found < 0) {
      extra.add(word);
    } else {
      position = found + 1;
    }
  }
  return extra;
}

/// The shot playing at [time] and when it began. Past the end, the last shot.
(int, double) shotAt(List<Segment> segments, double time) {
  var begins = 0.0;
  for (var i = 0; i < segments.length; i++) {
    final ends = begins + segments[i].length;
    if (time < ends || i == segments.length - 1) return (i, begins);
    begins = ends;
  }
  return (-1, 0);
}

/// Loudness along the timeline, read from each shot's own clip.
List<double> timelineLoudness(
  List<Segment> segments,
  List<List<double>> sources,
  double step,
) => [
  for (var i = 0; i * step < totalLength(segments); i++)
    () {
      final (index, begins) = shotAt(segments, i * step);
      final shot = segments[index];
      final source = sources[shot.media];
      final at = (shot.start + i * step - begins) ~/ step;
      return at < source.length ? source[at] : 0.0;
    }(),
];
