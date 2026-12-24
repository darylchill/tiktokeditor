import 'dart:typed_data';

/// 20261224 - Reads one chosen file. Throws text that is safe to show.
typedef MediaLoader = Future<MediaItem> Function();

/// A loaded clip or voiceover. [handle] is the browser's own data for it.
class MediaItem {
  /// 20261224 - Holds what was measured when the file was loaded.
  const MediaItem({
    required this.name,
    required this.duration,
    required this.loudness,
    required this.handle,
    this.thumbs = const [],
    this.sheet = '',
    this.silenceCut = 0,
  });

  final String name;
  final double duration;
  final List<double> loudness;
  final Object handle;

  /// Small frames, evenly spaced through the clip.
  final List<Uint8List> thumbs;
  final String sheet;

  /// Seconds of silence taken out of a voiceover when it was loaded.
  final double silenceCut;
}
