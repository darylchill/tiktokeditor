import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/video_styles.dart';
import '../../services/api.dart';
import '../ai/notifier.dart';
import 'models/edit.dart';
import 'models/edit_plan.dart';
import 'models/media_item.dart';
import 'models/rule_hit.dart';
import 'models/segment.dart';
import 'models/title_text.dart';
import 'state.dart';
import 'timing/captions.dart';
import 'timing/shots.dart';
import 'timing/sound.dart';

const _maxUndoSteps = 50;

/// 20261224 - Provides one project per tab number. The editor holds each open
/// one, so a closed project is disposed and its clips can be freed.
final projectProvider = NotifierProvider.autoDispose
    .family<ProjectNotifier, ProjectState, int>(ProjectNotifier.new);

/// 20261224 - Loads media, runs the AI edit, checks rules and changes shots.
class ProjectNotifier extends Notifier<ProjectState> {
  /// 20261224 - Creates the notifier for the tab with this [number].
  ProjectNotifier(this.number);

  final int number;
  Timer? _checkTimer;
  int _checkRun = 0;

  /// 20261224 - Starts an empty project and stops its timer when it closes.
  @override
  ProjectState build() {
    ref.onDispose(() => _checkTimer?.cancel());
    return ProjectState(number: number);
  }

  /// 20261224 - Replaces the state, unless the project was closed meanwhile.
  void _update(ProjectState Function(ProjectState) change) {
    if (ref.mounted) state = change(state);
  }

  /// 20261224 - Replaces the edit. The last export no longer matches it.
  void _change(Edit edit) =>
      state = state.copyWith(edit: edit, saved: () => null);

  /// 20261224 - Takes the skill of the project it was opened from. There is no
  /// text yet, so unlike [chooseStyle] nothing needs checking.
  void inheritStyle(VideoStyle style) => state = state.copyWith(style: style);

  /// Text changes look at once. Shots stay as they are until the next Start.
  void chooseStyle(VideoStyle style) {
    if (state.busy != null || style == state.style) return;
    state = state.copyWith(style: style, saved: () => null);
    unawaited(checkRules());
  }

  /// Loads files one at a time and keeps the good ones if another fails.
  Future<void> addMedia(
    List<MediaLoader> loaders, {
    required bool asVoice,
  }) async {
    if (loaders.isEmpty || state.busy != null) return;
    final failures = <String>[];
    for (final (i, load) in loaders.indexed) {
      _update(
        (s) => s.copyWith(
          error: () => null,
          busy: () => loaders.length == 1
              ? 'Reading file'
              : 'Reading file ${i + 1} of ${loaders.length}',
        ),
      );
      try {
        final item = await load();
        _update(
          (s) => s.copyWith(
            edit: asVoice
                ? s.edit.copyWith(voice: () => item)
                : s.edit.copyWith(clips: [...s.edit.clips, item]),
          ),
        );
      } catch (e) {
        failures.add('$e');
      }
    }
    _update(
      (s) => s.copyWith(
        busy: () => null,
        saved: () => null,
        error: () => failures.isEmpty ? null : failures.join('\n'),
      ),
    );
  }

  /// 20261224 - Goes back to the clips' own sound.
  void removeVoice() => _change(state.edit.copyWith(voice: () => null));

  /// 20261224 - Removes a clip with its shots, and renumbers the other shots.
  void removeClip(int index) {
    final edit = state.edit;
    _change(
      edit.copyWith(
        clips: [...edit.clips]..removeAt(index),
        segments: [
          for (final s in edit.segments)
            if (s.media != index)
              Segment(
                media: s.media > index ? s.media - 1 : s.media,
                start: s.start,
                end: s.end,
              ),
        ],
      ),
    );
    // Older steps point at clip numbers that no longer exist.
    state = state.copyWith(undoSteps: const [], selected: () => null);
  }

  /// 20261224 - Stores the script and checks it once typing pauses.
  void setScript(String value) {
    state = state.copyWith(script: value);
    _scheduleCheck();
  }

  /// 20261224 - Changes the opening title and checks it once typing pauses.
  void setTitle(TitleText value) {
    _change(state.edit.copyWith(title: value));
    _scheduleCheck();
  }

  /// 20261224 - Changes the captions, one sentence per line of [value].
  void setLines(String value) {
    _change(
      state.edit.copyWith(
        lines: [
          for (final line in value.split('\n'))
            if (line.trim().isNotEmpty) line.trim(),
        ],
      ),
    );
    _scheduleCheck();
  }

  /// 20261224 - Asks the AI for an edit and puts it on the timeline. A failure
  /// keeps the current edit and is shown in the state.
  Future<void> start() async {
    final ai = ref.read(aiProvider);
    if (state.missing(ai) != null) return;
    final asked = ai.option!;
    // 20261224 - The script and skill can still be changed while the AI works.
    final (:script, :style, :edit) = (
      script: state.script,
      style: state.style,
      edit: state.edit,
    );
    state = state.copyWith(
      busy: () => '${asked.label} is planning the edit',
      error: () => null,
    );
    try {
      final reply = await ref.read(apiProvider)('/api/plan', {
        'style': style.id,
        'provider': asked.id,
        'model': ai.model,
        'apiKey': ai.apiKey,
        'script': script,
        'voiceSeconds': edit.voice?.duration,
        'clips': [
          for (final c in edit.clips)
            {
              'name': c.name,
              'duration': c.duration,
              'sheet': c.sheet,
              'sound': [
                for (final (a, b) in voicedRanges(c.loudness, loudnessStep))
                  '${a.toStringAsFixed(1)}-${b.toStringAsFixed(1)}',
              ].join(', '),
            },
        ],
      });
      if (!ref.mounted) return;
      _applyPlan(reply as Map<String, dynamic>, script, style);
    } catch (e) {
      _update(
        (s) => s.copyWith(
          error: () => '$e'.replaceFirst('Exception: ', ''),
          busy: () => null,
          saved: () => null,
        ),
      );
      return;
    }
    await checkRules();
  }

  /// 20261224 - Turns the AI's [reply] into the new edit, or throws when it has
  /// no usable shots. [script] and [style] are the ones the AI was given.
  void _applyPlan(Map<String, dynamic> reply, String script, VideoStyle style) {
    final before = state.edit;
    final plan = EditPlan.fromJson(reply, [
      for (final c in before.clips) c.duration,
    ], script);
    if (plan.segments.isEmpty) {
      // 20261224 - Usually the clips don't match the script, so trying again
      // would not help. The AI's own notes say what is wrong.
      final reason = plan.warnings.isEmpty
          ? 'Try again.'
          : plan.warnings.join(' ');
      throw Exception('The AI found no usable shots. $reason');
    }
    final silent = before.voice == null && !before.clipsHaveSpeech;
    final extra = wordsNotInScript(script, plan.captionLines);
    state = state.copyWith(
      edit: before.copyWith(
        segments: _timedShots(plan, before, silent: silent),
        title: plan.title,
        lines: plan.captionLines,
      ),
      undoSteps: before.segments.isEmpty
          ? null
          : [...state.undoSteps, before.segments],
      cutStyle: style,
      selected: () => null,
      notes: [
        if (silent)
          'No speech found in these clips, so captions are paced for reading. '
              'Add a voiceover to time them to a voice.',
        if (extra.isNotEmpty)
          'These caption words differ from your script: '
              '${extra.toSet().join(', ')}',
        ...plan.warnings,
      ],
      busy: () => null,
      saved: () => null,
    );
  }

  /// 20261224 - Times the shots to the voiceover, or to reading speed when
  /// [silent]. Clips that keep their own speech keep the AI's cuts.
  List<Segment> _timedShots(EditPlan plan, Edit edit, {required bool silent}) {
    final voice = edit.voice;
    if (voice == null && !silent) return plan.segments;
    final target = voice?.duration ?? readingSeconds(plan.captionLines);
    final heard = voice == null
        ? <(double, double)>[]
        : voicedRanges(voice.loudness, loudnessStep);
    final cues = buildCaptions(
      plan.captionLines,
      heard.isEmpty ? [(0, target)] : heard,
    );
    return alignToLines(
      plan.segments,
      plan.shotLines,
      lineStarts(plan.captionLines, cues),
      [for (final c in edit.clips) c.duration],
      target,
    );
  }

  /// 20261224 - Waits for a pause in typing before asking the server.
  void _scheduleCheck() {
    _checkTimer?.cancel();
    _checkTimer = Timer(const Duration(milliseconds: 700), checkRules);
  }

  /// Checks the script and everything shown on screen against the skill rules.
  Future<void> checkRules() async {
    if (!ref.mounted) return;
    _checkTimer?.cancel();
    final run = ++_checkRun;
    final title = state.edit.title;
    final text = [
      state.script,
      title.brand,
      title.product,
      title.ingredients,
      ...state.edit.lines,
    ].join('\n');
    List<RuleHit>? found;
    String? failure;
    try {
      final hits = await ref.read(apiProvider)('/api/check', {
        'style': state.style.id,
        'text': text,
      }) as List;
      final seen = <String>{};
      found = [
        for (final h in hits.cast<Map<String, dynamic>>())
          if (seen.add('${h['found']}'.toLowerCase()))
            RuleHit(h['level'] == 'BLOCK', '${h['found']}', '${h['why']}'),
      ];
    } catch (e) {
      failure = 'The rule check did not run: $e';
    }
    // 20261224 - A slow older answer must not replace a newer one.
    if (run != _checkRun) return;
    _update((s) => s.copyWith(ruleHits: found, checkError: () => failure));
  }

  /// 20261224 - Chooses a shot on the timeline, or none.
  void select(int? index) => state = state.copyWith(selected: () => index);

  /// 20261224 - Remembers the shots so [undo] can bring them back.
  void beginEdit() {
    final steps = [...state.undoSteps, state.edit.segments];
    if (steps.length > _maxUndoSteps) steps.removeAt(0);
    state = state.copyWith(undoSteps: steps);
  }

  /// 20261224 - Brings back the shots from before the last change.
  void undo() {
    if (!state.canUndo) return;
    final steps = [...state.undoSteps];
    _change(state.edit.copyWith(segments: steps.removeLast()));
    state = state.copyWith(undoSteps: steps, selected: () => null);
  }

  /// 20261224 - Adds one whole clip to the end of the timeline.
  void addToTimeline(int media) {
    beginEdit();
    final edit = state.edit;
    _change(
      edit.copyWith(
        segments: [
          ...edit.segments,
          Segment(media: media, start: 0, end: edit.clips[media].duration),
        ],
      ),
    );
  }

  /// 20261224 - Removes the chosen shot from the timeline.
  void deleteSelected() {
    final i = state.selected;
    if (i == null) return;
    beginEdit();
    _change(
      state.edit.copyWith(segments: [...state.edit.segments]..removeAt(i)),
    );
    select(null);
  }

  /// 20261224 - Moves the chosen shot [by] places, staying inside the timeline.
  void moveSelected(int by) {
    final i = state.selected;
    final shots = [...state.edit.segments];
    if (i == null || i + by < 0 || i + by >= shots.length) return;
    beginEdit();
    shots.insert(i + by, shots.removeAt(i));
    _change(state.edit.copyWith(segments: shots));
    select(i + by);
  }

  /// Cuts the shot under [time] in two, unless a piece would be too short.
  void splitAt(double time) {
    final edit = state.edit;
    if (time >= edit.clipsLength) return;
    final (i, begins) = shotAt(edit.segments, time);
    if (i < 0) return;
    final s = edit.segments[i];
    final cut = s.start + time - begins;
    if (cut - s.start < minSegmentSeconds || s.end - cut < minSegmentSeconds) {
      return;
    }
    beginEdit();
    _change(
      edit.copyWith(
        segments: [...edit.segments]
          ..replaceRange(i, i + 1, [
            s.copyWith(end: cut),
            s.copyWith(start: cut),
          ]),
      ),
    );
    select(i + 1);
  }

  /// Moves one edge by [seconds]. Call [beginEdit] once when the drag starts.
  void trim(int index, double seconds, {required bool left}) {
    final edit = state.edit;
    final s = edit.segments[index];
    final shots = [...edit.segments];
    shots[index] = left
        ? s.copyWith(
            start: (s.start + seconds).clamp(0, s.end - minSegmentSeconds),
          )
        : s.copyWith(
            end: (s.end + seconds).clamp(
              s.start + minSegmentSeconds,
              max(s.start + minSegmentSeconds, edit.clips[s.media].duration),
            ),
          );
    _change(edit.copyWith(segments: shots));
  }

  /// 20261224 - Shows work done from outside, such as an export, or its end.
  void setBusy(String? value) => _update(
    (s) =>
        s.copyWith(busy: () => value, saved: value == null ? null : () => null),
  );

  /// 20261224 - Records where the finished video was saved.
  void setSaved(String value) => _update((s) => s.copyWith(saved: () => value));

  /// 20261224 - Shows a problem, or clears it with null.
  void setError(String? value) =>
      _update((s) => s.copyWith(error: () => value));
}
