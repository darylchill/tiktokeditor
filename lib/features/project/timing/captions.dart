import 'dart:math';

import '../models/caption_cue.dart';
import '../models/segment.dart';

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

/// 20261225 - Shows each of [lines] whole, for as long as its shots play. A shot
/// without a known line gets no label.
List<CaptionCue> shotLabels(List<String> lines, List<Segment> segments) {
  final labels = <CaptionCue>[];
  var begins = 0.0;
  var last = 0;
  for (final s in segments) {
    final ends = begins + s.length;
    if (s.line >= 1 && s.line <= lines.length) {
      final from = s.line == last ? labels.removeLast().start : begins;
      labels.add(
        CaptionCue([
          for (final word in lines[s.line - 1].split(RegExp(r'\s+')))
            if (word.isNotEmpty) TimedWord(word, from, ends),
        ]),
      );
      last = s.line;
    } else {
      last = 0;
    }
    begins = ends;
  }
  return labels;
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
