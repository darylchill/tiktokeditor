const minSegmentSeconds = 0.4;

/// 20261225 - How fast a shot can play.
const shotSpeeds = [1.0, 1.5, 2.0];

/// A piece of one source clip placed on the timeline.
class Segment {
  const Segment({
    required this.media,
    required this.start,
    required this.end,
    this.line = 0,
    this.speed = 1,
  });

  /// Index into the loaded media list.
  final int media;
  final double start;
  final double end;

  /// The caption line this shot illustrates, from 1. 0 when unknown.
  final int line;

  /// 20261225 - How many seconds of the clip play in one second.
  final double speed;

  /// 20261225 - Seconds on the timeline, which a faster shot has fewer of.
  double get length => (end - start) / speed;

  /// 20261225 - The moment of the clip shown [seconds] into the shot.
  double sourceAt(double seconds) => start + seconds * speed;

  Segment copyWith({int? media, double? start, double? end, double? speed}) =>
      Segment(
        media: media ?? this.media,
        start: start ?? this.start,
        end: end ?? this.end,
        line: line,
        speed: speed ?? this.speed,
      );
}
