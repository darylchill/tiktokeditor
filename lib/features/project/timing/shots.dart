import 'dart:math';

import '../models/segment.dart';

double totalLength(List<Segment> segments) =>
    segments.fold(0.0, (sum, s) => sum + s.length);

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

/// Stretches or trims [segments] towards [target] seconds without leaving the
/// source clips. May still fall short when there is not enough footage. Expects
/// normal speed, which every shot has when the AI places it.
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
