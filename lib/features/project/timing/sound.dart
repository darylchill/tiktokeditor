import 'dart:math';

import '../models/segment.dart';
import 'shots.dart';

/// Seconds between two loudness values.
const loudnessStep = 0.05;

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
      final at = shot.sourceAt(i * step - begins) ~/ step;
      return at < source.length ? source[at] : 0.0;
    }(),
];
