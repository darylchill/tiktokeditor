import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'browser.dart';
import 'controller.dart';
import 'plan.dart';
import 'editor_screen.dart';

const _left = 76.0;
const _rulerHeight = 22.0;

class Timeline extends StatefulWidget {
  const Timeline(this.controller, this.player, {super.key});
  final EditorController controller;
  final Player player;

  @override
  State<Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<Timeline> {
  final _scroll = ScrollController();
  double _zoom = 60; // Pixels per second.

  EditorController get c => widget.controller;
  Player get player => widget.player;

  @override
  void initState() {
    super.initState();
    player.position.addListener(_follow);
  }

  @override
  void dispose() {
    player.position.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  void _follow() {
    if (!player.playing || !_scroll.hasClients) return;
    final x = player.position.value * _zoom;
    final view = _scroll.position;
    if (x < view.pixels || x > view.pixels + view.viewportDimension - 60) {
      _scroll.jumpTo(min(x, view.maxScrollExtent));
    }
  }

  @override
  Widget build(BuildContext context) {
    final editable = c.busy == null;
    final selected = editable ? c.selected : null;
    Widget tool(IconData icon, String tip, VoidCallback? action) =>
        IconButton(tooltip: tip, onPressed: action, icon: Icon(icon, size: 18));
    return Column(
      children: [
        SizedBox(
          height: 38,
          child: Row(
            children: [
              const SizedBox(width: 8),
              tool(
                Icons.undo,
                'Undo clip change',
                editable && c.canUndo ? c.undo : null,
              ),
              tool(
                Icons.content_cut,
                'Split at playhead',
                editable && c.segments.isNotEmpty
                    ? () => c.splitAt(player.position.value)
                    : null,
              ),
              tool(
                Icons.delete_outline,
                'Delete shot',
                selected == null ? null : c.deleteSelected,
              ),
              tool(
                Icons.arrow_back,
                'Move shot earlier',
                selected == null || selected == 0
                    ? null
                    : () => c.moveSelected(-1),
              ),
              tool(
                Icons.arrow_forward,
                'Move shot later',
                selected == null || selected == c.segments.length - 1
                    ? null
                    : () => c.moveSelected(1),
              ),
              const Spacer(),
              const Icon(Icons.zoom_out, size: 16),
              SizedBox(
                width: 140,
                child: Slider(
                  min: 20,
                  max: 200,
                  value: _zoom,
                  onChanged: (v) => setState(() => _zoom = v),
                ),
              ),
              const Icon(Icons.zoom_in, size: 16),
              const SizedBox(width: 12),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFF303038)),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(
                width: _left,
                child: Padding(
                  padding: EdgeInsets.only(top: _rulerHeight),
                  child: Column(
                    children: [
                      _Label('Title', 28),
                      _Label('Clips', 62),
                      _Label('Captions', 32),
                      _Label('Sound', 40),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: max(box.maxWidth, c.duration * _zoom + 80),
                      height: box.maxHeight,
                      child: _tracks(editable),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tracks(bool editable) {
    void seek(double x) => player.seek(x / _zoom);
    var at = 0.0;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: _rulerHeight,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: editable ? (d) => seek(d.localPosition.dx) : null,
            onHorizontalDragUpdate: editable
                ? (d) => seek(d.localPosition.dx)
                : null,
            child: CustomPaint(painter: _Ruler(_zoom)),
          ),
        ),
        if (!c.title.isEmpty && c.duration > 0)
          Positioned(
            left: 0,
            top: _rulerHeight + 2,
            width: min(titleSeconds, c.duration) * _zoom,
            height: 24,
            child: _Block(
              color: const Color(0xFF7A5AF0),
              text: '${c.title.brand} ${c.title.product}'.trim(),
            ),
          ),
        for (final (i, s) in c.segments.indexed)
          () {
            final begins = at;
            at += s.length;
            return Positioned(
              left: begins * _zoom,
              top: _rulerHeight + 30,
              width: s.length * _zoom,
              height: 58,
              child: _ShotBlock(
                clip: c.clips[s.media],
                shot: s,
                selected: c.selected == i,
                onTap: editable
                    ? () {
                        c.select(i);
                        final t = player.position.value;
                        if (t < begins || t > begins + s.length) {
                          player.seek(begins);
                        }
                      }
                    : null,
                onTrimStart: c.beginEdit,
                onTrim: (dx, left) => c.trim(i, dx / _zoom, left: left),
              ),
            );
          }(),
        for (final cue in c.cues)
          Positioned(
            left: cue.start * _zoom,
            top: _rulerHeight + 92,
            width: max(4, (cue.end - cue.start) * _zoom - 1),
            height: 28,
            child: _Block(
              color: const Color(0xFFB3303F),
              text: cue.words.map((w) => w.text).join(' '),
            ),
          ),
        if (c.duration > 0)
          Positioned(
            left: 0,
            top: _rulerHeight + 124,
            width: c.duration * _zoom,
            height: 36,
            child: CustomPaint(painter: _Wave(c.loudness, _zoom)),
          ),
        ValueListenableBuilder(
          valueListenable: player.position,
          builder: (context, time, child) => Positioned(
            left: time * _zoom - 1,
            top: 0,
            bottom: 0,
            width: 2,
            child: child!,
          ),
          child: const IgnorePointer(child: ColoredBox(color: Colors.white)),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.height);
  final String text;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.only(left: 12),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12, color: Color(0xFF9A9AA5)),
    ),
  );
}

class _Block extends StatelessWidget {
  const _Block({required this.color, required this.text});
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

class _ShotBlock extends StatelessWidget {
  const _ShotBlock({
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
              thumbs[((shot.start + x / box.maxWidth * shot.length) /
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
          if (selected) ...[_handle(true), _handle(false)],
        ],
      ),
    ),
  );
}

class _Ruler extends CustomPainter {
  _Ruler(this.zoom);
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
          style: const TextStyle(fontSize: 10, color: Color(0xFF9A9AA5)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(x + 3, 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_Ruler old) => old.zoom != zoom;
}

class _Wave extends CustomPainter {
  _Wave(this.loudness, this.zoom);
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
  bool shouldRepaint(_Wave old) =>
      old.zoom != zoom ||
      old.loudness.length != loudness.length ||
      !identical(old.loudness, loudness);
}
