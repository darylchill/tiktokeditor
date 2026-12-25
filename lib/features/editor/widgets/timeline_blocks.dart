import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../project/models/media_item.dart';
import '../../project/models/segment.dart';
import '../../project/timing/sound.dart';

/// 20261225 - A speed as people write it, such as 2x or 1.5x.
String speedLabel(double speed) =>
    '${speed.toStringAsFixed(speed % 1 == 0 ? 0 : 1)}x';

/// 20261224 - The name of a track, beside it.
class TimelineLabel extends StatelessWidget {
  const TimelineLabel(this.text, this.height, {super.key});
  final String text;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.only(left: 12),
    child: Text(text, style: const TextStyle(fontSize: 12, color: faint)),
  );
}

/// 20261224 - A coloured block of text, for titles and captions.
class TextBlock extends StatelessWidget {
  const TextBlock({super.key, required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(4),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 5),
    alignment: Alignment.centerLeft,
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.clip,
      softWrap: false,
      style: const TextStyle(fontSize: 11, color: Colors.white),
    ),
  );
}

/// 20261224 - A shot, drawn from its frames. Once chosen, its edges can be dragged.
class ShotBlock extends StatelessWidget {
  const ShotBlock({
    super.key,
    required this.clip,
    required this.shot,
    required this.selected,
    required this.onTap,
    required this.onTrimStart,
    required this.onTrim,
  });

  final MediaItem clip;
  final Segment shot;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback onTrimStart;
  final void Function(double dx, bool left) onTrim;

  /// Frames from the part of the clip this shot uses.
  Widget _filmstrip(BuildContext context, BoxConstraints box) {
    final width = box.maxHeight * 9 / 16, thumbs = clip.thumbs;
    return Stack(
      children: [
        for (var x = 0.0; x < box.maxWidth; x += width)
          Positioned(
            left: x,
            top: 0,
            bottom: 0,
            width: width,
            child: Image.memory(
              thumbs[(shot.sourceAt(x / box.maxWidth * shot.length) /
                      clip.duration *
                      thumbs.length)
                  .floor()
                  .clamp(0, thumbs.length - 1)],
              fit: BoxFit.cover,
              gaplessPlayback: true,
              opacity: const AlwaysStoppedAnimation(0.8),
            ),
          ),
      ],
    );
  }

  /// 20261224 - An edge that trims the shot when dragged.
  Widget _handle(bool left) => Positioned(
    left: left ? 0 : null,
    right: left ? null : 0,
    top: 0,
    bottom: 0,
    width: 10,
    child: MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        // Keeps the edge under the mouse from the first pixel.
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: (_) => onTrimStart(),
        onHorizontalDragUpdate: (d) => onTrim(d.delta.dx, left),
        child: Container(
          color: accent,
          child: const Icon(
            Icons.drag_indicator,
            size: 10,
            color: Colors.black,
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 1),
    child: GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: ColoredBox(
              color: const Color(0xFF26454A),
              child: LayoutBuilder(builder: _filmstrip),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: selected ? accent : const Color(0xFF3C6A70),
                width: selected ? 2 : 1,
              ),
            ),
          ),
          if (shot.speed != 1)
            Positioned(
              left: selected ? 14 : 5,
              top: 5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  speedLabel(shot.speed),
                  style: const TextStyle(fontSize: 10, color: Colors.white),
                ),
              ),
            ),
          if (selected) ...[_handle(true), _handle(false)],
        ],
      ),
    ),
  );
}

/// 20261224 - The seconds along the top.
class RulerPainter extends CustomPainter {
  RulerPainter(this.zoom);
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..color = const Color(0xFF4A4A55);
    final every = zoom < 35 ? 5 : 1;
    for (var s = 0; s * zoom < size.width; s += every) {
      final x = s * zoom;
      canvas.drawLine(Offset(x, 14), Offset(x, size.height), line);
      final text = TextPainter(
        text: TextSpan(
          text: '${s}s',
          style: const TextStyle(fontSize: 10, color: faint),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(x + 3, 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(RulerPainter old) => old.zoom != zoom;
}

/// 20261224 - How loud each moment is.
class WavePainter extends CustomPainter {
  WavePainter(this.loudness, this.zoom);
  final List<double> loudness;
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = loudness.fold(0.0, max);
    if (peak == 0) return;
    final bar = Paint()..color = const Color(0xFF3E8E7E);
    final width = max(1.0, loudnessStep * zoom - 1);
    for (var i = 0; i < loudness.length; i++) {
      final h = max(1.0, loudness[i] / peak * size.height);
      final x = i * loudnessStep * zoom;
      canvas.drawRect(Rect.fromLTWH(x, (size.height - h) / 2, width, h), bar);
    }
  }

  @override
  bool shouldRepaint(WavePainter old) =>
      old.zoom != zoom ||
      old.loudness.length != loudness.length ||
      !identical(old.loudness, loudness);
}
