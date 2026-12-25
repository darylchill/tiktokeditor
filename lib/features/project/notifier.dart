import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/video_styles.dart';
import '../../services/api.dart';
import '../ai/notifier.dart';
import '../ai/state.dart';
import '../styles/notifier.dart';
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

  /// 20261225 - Continues a project from an earlier visit. Its text is checked
  /// again, because the rules may have changed since.
  void restore(ProjectState saved) {
    state = saved;
    if (saved.hasWork) unawaited(checkRules());
  }

  /// 20261225 - Takes over a style chosen by hand from the project it was opened
  /// from. A suggested one belongs to that project's own clips.
  void inheritStyle(ProjectState from) {
    if (from.styleSource != StyleSource.chosen) return;
    state = state.copyWith(style: from.style, styleSource: StyleSource.chosen);
  }

  /// 20261225 - Takes over what was asked for, when one request covers several
  /// videos.
  void inheritRequest(ProjectState from) =>
      state = state.copyWith(request: from.request, examples: from.examples);

  /// Text changes look at once. Shots stay as they are until the next Start.
  void chooseStyle(VideoStyle style) {
    if (state.busy != null) return;
    final same = style == state.style;
    state = state.copyWith(
      style: style,
      styleSource: StyleSource.chosen,
      styleReason: () => null,
      draft: () => null,
      saved: same ? null : () => null,
    );
    if (!same) unawaited(checkRules());
  }

  /// 20261225 - Stores what the person wants. A suggestion made for other words
  /// no longer counts, but a style chosen by hand does.
  void setRequest(String value) {
    state = state.copyWith(request: value);
    _forgetSuggestion();
  }

  /// 20261225 - Lets the next Start ask for a style again.
  void _forgetSuggestion() {
    if (state.styleSource != StyleSource.suggested && state.draft == null) {
      return;
    }
    state = state.copyWith(
      styleSource: StyleSource.none,
      styleReason: () => null,
      draft: () => null,
    );
  }

  /// 20261225 - Adds videos to copy the editing from, up to [maxExamples].
  Future<void> addExamples(List<MediaLoader> loaders) async {
    if (loaders.isEmpty || state.busy != null) return;
    final room = maxExamples - state.examples.length;
    _forgetSuggestion();
    await _load(
      loaders.take(room).toList(),
      (s, item) => s.copyWith(examples: [...s.examples, item]),
      problem: loaders.length > room
          ? 'Only $maxExamples example videos can be used, so the rest were '
                'left out.'
          : null,
    );
  }

  /// 20261225 - Removes one example video.
  void removeExample(int index) {
    state = state.copyWith(examples: [...state.examples]..removeAt(index));
    _forgetSuggestion();
  }

  /// Loads files one at a time and keeps the good ones if another fails.
  Future<void> addMedia(
    List<MediaLoader> loaders, {
    required bool asVoice,
  }) async {
    if (loaders.isEmpty || state.busy != null) return;
    await _load(
      loaders,
      (s, item) => s.copyWith(
        saved: () => null,
        edit: asVoice
            ? s.edit.copyWith(voice: () => item)
            : s.edit.copyWith(clips: [...s.edit.clips, item]),
      ),
    );
  }

  /// 20261225 - Reads each file and lets [add] store it. Shows any that failed,
  /// after the [problem] already known.
  Future<void> _load(
    List<MediaLoader> loaders,
    ProjectState Function(ProjectState, MediaItem) add, {
    String? problem,
  }) async {
    final failures = <String>[?problem];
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
        _update((s) => add(s, item));
      } catch (e) {
        failures.add('$e');
      }
    }
    _update(
      (s) => s.copyWith(
        busy: () => null,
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
              s.copyWith(media: s.media > index ? s.media - 1 : s.media),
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

  /// 20261225 - Asks the AI which style fits. With [learn] it writes a new one
  /// from the examples, whatever fits.
  Future<void> suggestStyle({bool learn = false}) async {
    final ai = ref.read(aiProvider);
    if (!state.canSuggest(ai) || !await _suggest(ai, learn: learn)) return;
    _update((s) => s.copyWith(busy: () => null));
    await checkRules();
  }

  /// 20261225 - Stores the AI's suggestion. Answers true with the project still
  /// busy when there is a style to go on with, or false when it failed or wrote
  /// a new style that needs a review first.
  Future<bool> _suggest(AiState ai, {bool learn = false}) async {
    state = state.copyWith(
      busy: () => learn
          ? '${ai.option!.label} is learning the style'
          : '${ai.option!.label} is choosing a style',
      error: () => null,
    );
    try {
      final reply = await ref.read(apiProvider)('/api/suggest', {
        'provider': ai.option!.id,
        'model': ai.model,
        'apiKey': ai.apiKey,
        'request': state.request,
        'script': state.script,
        'clips': [for (final c in state.edit.clips) _described(c)],
        'examples': [for (final e in state.examples) _described(e)],
        'learn': learn,
      }) as Map<String, dynamic>;
      final draft = reply['draft'] as Map<String, dynamic>?;
      if (!ref.mounted) return false;
      final style = draft == null
          ? await ref.read(stylesProvider.notifier).find('${reply['style']}')
          : null;
      _update(
        (s) => s.copyWith(
          style: style,
          styleSource: draft == null ? StyleSource.suggested : StyleSource.none,
          styleReason: () => '${reply['reason'] ?? ''}',
          draft: () => draft,
          busy: draft == null ? null : () => null,
          saved: style == null || style == s.style ? null : () => null,
        ),
      );
      return ref.mounted && draft == null;
    } catch (e) {
      _fail(e);
      return false;
    }
  }

  /// 20261225 - Saves the reviewed style and uses it. Returns what went wrong,
  /// or null.
  Future<String?> saveStyle(Map<String, dynamic> reviewed) async {
    try {
      final style = await ref.read(stylesProvider.notifier).save(reviewed);
      if (ref.mounted) chooseStyle(style);
      return null;
    } on FormatException catch (e) {
      return e.message;
    } catch (e) {
      return '$e'.replaceFirst('Exception: ', '');
    }
  }

  /// 20261225 - Drops the new style and stays with the one before it, so Start
  /// does not write the same one again.
  void discardStyle() => chooseStyle(state.style);

  /// 20261225 - What the AI is told about a video: still frames, never the file.
  Map<String, Object> _described(MediaItem video) => {
    'name': video.name,
    'duration': video.duration,
    'sheet': video.sheet,
    'sound': [
      for (final (a, b) in voicedRanges(video.loudness, loudnessStep))
        '${a.toStringAsFixed(1)}-${b.toStringAsFixed(1)}',
    ].join(', '),
  };

  /// 20261225 - Ends the work under way and shows why it failed.
  void _fail(Object error) => _update(
    (s) => s.copyWith(
      error: () => '$error'.replaceFirst('Exception: ', ''),
      busy: () => null,
      saved: () => null,
    ),
  );

  /// 20261224 - Asks the AI for an edit and puts it on the timeline. A failure
  /// keeps the current edit and is shown in the state. Without a style yet, the
  /// AI is asked for one first.
  Future<void> start() async {
    final ai = ref.read(aiProvider);
    if (state.missing(ai) != null) return;
    if (state.styleSource == StyleSource.none && !await _suggest(ai)) return;
    if (!ref.mounted) return;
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
        'request': state.request,
        'script': script,
        'voiceSeconds': edit.voice?.duration,
        'clips': [for (final c in edit.clips) _described(c)],
      });
      if (!ref.mounted) return;
      _applyPlan(reply as Map<String, dynamic>, script, style);
    } catch (e) {
      _fail(e);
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
    // 20261225 - Color labels follow the shots, so silence needs no pacing.
    final silent =
        !style.colorLabels && before.voice == null && !before.clipsHaveSpeech;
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
    final cut = s.sourceAt(time - begins);
    final shortest = minSegmentSeconds * s.speed;
    if (cut - s.start < shortest || s.end - cut < shortest) {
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

  /// 20261225 - Plays the chosen shot at [speed], unless that makes it too short.
  void setSpeed(double speed) {
    final i = state.selected;
    if (i == null) return;
    final shot = state.edit.segments[i];
    final faster = shot.copyWith(speed: speed);
    if (speed == shot.speed || faster.length < minSegmentSeconds) return;
    beginEdit();
    _change(
      state.edit.copyWith(segments: [...state.edit.segments]..[i] = faster),
    );
  }

  /// Moves one edge by [seconds] on the timeline. Call [beginEdit] once when the drag starts.
  void trim(int index, double seconds, {required bool left}) {
    final edit = state.edit;
    final s = edit.segments[index];
    final by = seconds * s.speed, shortest = minSegmentSeconds * s.speed;
    final shots = [...edit.segments];
    shots[index] = left
        ? s.copyWith(start: (s.start + by).clamp(0, s.end - shortest))
        : s.copyWith(
            end: (s.end + by).clamp(
              s.start + shortest,
              max(s.start + shortest, edit.clips[s.media].duration),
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
