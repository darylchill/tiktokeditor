import 'dart:js_interop';
import 'dart:math';

import 'package:web/web.dart' as web;

import '../../config/video_styles.dart';
import '../../features/project/models/caption_cue.dart';
import '../../features/project/models/edit.dart';
import '../../features/project/models/title_text.dart';
import '../../features/project/timing/captions.dart';

/// 20261224 - Picture size of the preview and the export.
const pictureWidth = 1080, pictureHeight = 1920;
const _font = '"Avenir Next Condensed", Impact, "Arial Narrow", sans-serif';

/// Draws the title and captions. Preview and export both use this.
void drawText(
  web.CanvasRenderingContext2D g,
  double time,
  VideoStyle style,
  TitleText title,
  List<CaptionCue> cues,
) {
  g
    ..textAlign = 'center'
    ..textBaseline = 'middle'
    ..lineJoin = 'round';

  double fit(String text, double size, double maxWidth, [int weight = 900]) {
    g.font = '$weight ${size}px $_font';
    final width = g.measureText(text).width;
    return width <= maxWidth ? size : size * maxWidth / width;
  }

  void outlined(String text, double x, double y, double size, double edge) {
    g
      ..font = '900 ${size}px $_font'
      ..lineWidth = size * edge
      ..strokeStyle = '#000'.toJS
      ..fillStyle = '#fff'.toJS
      ..strokeText(text, x, y)
      ..fillText(text, x, y);
  }

  if (time < titleSeconds && !title.isEmpty) {
    var y = pictureHeight * style.titleTop;
    final (brandSize, productSize, detailSize) = style.titleSizes;
    for (final (text, size) in [
      (title.brand, brandSize),
      (title.product, productSize),
      (title.ingredients, detailSize),
    ]) {
      if (text.isEmpty) continue;
      final upper = text.toUpperCase();
      var lines = [upper];
      var fitted = fit(upper, size, pictureWidth * 0.86);
      // Two lines read better than one small one.
      if (fitted < size * 0.75) {
        lines = splitInTwo(upper);
        fitted = lines
            .map((l) => fit(l, size, pictureWidth * 0.86))
            .reduce(min);
      }
      for (final line in lines) {
        outlined(line, pictureWidth / 2, y + fitted / 2, fitted, 0.12);
        y += fitted * 1.12;
      }
    }
  }

  CaptionCue? cue;
  for (final (i, c) in cues.indexed) {
    final next = i + 1 < cues.length ? cues[i + 1].start : double.infinity;
    if (time >= c.start && time < min(c.end + 0.4, next)) cue = c;
  }
  if (cue == null) return;
  final words = [for (final w in cue.words) w.text.toUpperCase()];
  final size = fit(
    words.join('  '),
    style.captionSize,
    pictureWidth * style.captionWidth,
  );
  g.font = '900 ${size}px $_font';
  final gap = size * 0.3;
  final widths = [for (final w in words) g.measureText(w).width];
  final total = widths.fold(0.0, (a, b) => a + b) + gap * (words.length - 1);
  var x = (pictureWidth - total) / 2;
  final y = pictureHeight * style.captionHeight;
  final current = cue.words.lastIndexWhere((w) => w.start <= time);
  for (var i = 0; i < words.length; i++) {
    if (i == current) {
      g
        ..fillStyle = '#e3132b'.toJS
        ..beginPath()
        ..roundRect(
          x - gap * 0.45,
          y - size * 0.6,
          widths[i] + gap * 0.9,
          size * 1.2,
          (size * 0.18).toJS,
        )
        ..fill();
    }
    outlined(words[i], x + widths[i] / 2, y, size, 0.14);
    x += widths[i] + gap;
  }
}
