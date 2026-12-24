import 'segment.dart';
import 'title_text.dart';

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
