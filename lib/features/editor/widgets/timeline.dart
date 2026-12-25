import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';
import '../../../services/player.dart';
import '../../project/models/edit.dart';
import '../../project/models/segment.dart';
import '../../project/notifier.dart';
import '../../project/state.dart';
import 'timeline_blocks.dart';

const _left = 76.0;
const _rulerHeight = 22.0;

/// 20261224 - The tracks of the edit, with the tools that change its shots.
class Timeline extends ConsumerStatefulWidget {
  /// 20261224 - Edits the [project] on screen. Key it by project, so scroll and
  /// zoom stay with their own.
  const Timeline(this.project, {super.key});
  final ProjectState project;

  @override
  ConsumerState<Timeline> createState() => _TimelineState();
}

/// 20261224 - Owns the zoom and scroll, which are only about the view.
class _TimelineState extends ConsumerState<Timeline> {
  final _scroll = ScrollController();
  double _zoom = 60; // Pixels per second.

  late final Player player = ref.read(playerProvider);
  ProjectState get project => widget.project;
  Edit get edit => project.edit;
  ProjectNotifier get actions =>
      ref.read(projectProvider(project.number).notifier);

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

  /// 20261224 - Keeps the playhead in view during playback.
  void _follow() {
    if (!player.playing.value || !_scroll.hasClients) return;
    final x = player.position.value * _zoom;
    final view = _scroll.position;
    if (x < view.pixels || x > view.pixels + view.viewportDimension - 60) {
      _scroll.jumpTo(min(x, view.maxScrollExtent));
    }
  }

  @override
  Widget build(BuildContext context) {
    final editable = project.busy == null;
    final selected = editable ? project.selected : null;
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
                editable && project.canUndo ? actions.undo : null,
              ),
              tool(
                Icons.content_cut,
                'Split at playhead',
                editable && edit.segments.isNotEmpty
                    ? () => actions.splitAt(player.position.value)
                    : null,
              ),
              tool(
                Icons.delete_outline,
                'Delete shot',
                selected == null ? null : actions.deleteSelected,
              ),
              tool(
                Icons.arrow_back,
                'Move shot earlier',
                selected == null || selected == 0
                    ? null
                    : () => actions.moveSelected(-1),
              ),
              tool(
                Icons.arrow_forward,
                'Move shot later',
                selected == null || selected == edit.segments.length - 1
                    ? null
                    : () => actions.moveSelected(1),
              ),
              _speedMenu(selected),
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
        const Divider(height: 1, color: lineColor),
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
                      TimelineLabel('Title', 28),
                      TimelineLabel('Clips', 62),
                      TimelineLabel('Captions', 32),
                      TimelineLabel('Sound', 40),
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
                      width: max(box.maxWidth, edit.duration * _zoom + 80),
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

  /// 20261225 - Shows the chosen shot's speed and offers the others. A speed that
  /// would make the shot too short cannot be picked.
  Widget _speedMenu(int? selected) {
    final shot = selected == null ? null : edit.segments[selected];
    return PopupMenuButton<double>(
      tooltip: 'Shot speed',
      enabled: shot != null,
      initialValue: shot?.speed,
      onSelected: actions.setSpeed,
      itemBuilder: (_) => [
        for (final speed in shotSpeeds)
          PopupMenuItem(
            value: speed,
            enabled: shot!.copyWith(speed: speed).length >= minSegmentSeconds,
            child: Text(speedLabel(speed)),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.speed, size: 18, color: shot == null ? faint : null),
            const SizedBox(width: 5),
            Text(
              speedLabel(shot?.speed ?? 1),
              style: TextStyle(
                fontSize: 12,
                color: shot == null ? faint : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 20261224 - Places the title, shots, captions, sound and playhead by time.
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
            child: CustomPaint(painter: RulerPainter(_zoom)),
          ),
        ),
        if (!edit.title.isEmpty && edit.duration > 0)
          Positioned(
            left: 0,
            top: _rulerHeight + 2,
            width: min(titleSeconds, edit.duration) * _zoom,
            height: 24,
            child: TextBlock(
              color: const Color(0xFF7A5AF0),
              text: '${edit.title.brand} ${edit.title.product}'.trim(),
            ),
          ),
        for (final (i, s) in edit.segments.indexed)
          () {
            final begins = at;
            at += s.length;
            return Positioned(
              left: begins * _zoom,
              top: _rulerHeight + 30,
              width: s.length * _zoom,
              height: 58,
              child: ShotBlock(
                clip: edit.clips[s.media],
                shot: s,
                selected: project.selected == i,
                onTap: editable
                    ? () {
                        actions.select(i);
                        final t = player.position.value;
                        if (t < begins || t > begins + s.length) {
                          player.seek(begins);
                        }
                      }
                    : null,
                onTrimStart: actions.beginEdit,
                onTrim: (dx, left) => actions.trim(i, dx / _zoom, left: left),
              ),
            );
          }(),
        for (final cue in edit.cuesFor(project.style))
          Positioned(
            left: cue.start * _zoom,
            top: _rulerHeight + 92,
            width: max(4, (cue.end - cue.start) * _zoom - 1),
            height: 28,
            child: TextBlock(
              color: const Color(0xFFB3303F),
              text: cue.words.map((w) => w.text).join(' '),
            ),
          ),
        if (edit.duration > 0)
          Positioned(
            left: 0,
            top: _rulerHeight + 124,
            width: edit.duration * _zoom,
            height: 36,
            child: CustomPaint(painter: WavePainter(edit.loudness, _zoom)),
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
