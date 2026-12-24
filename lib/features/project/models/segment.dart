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
