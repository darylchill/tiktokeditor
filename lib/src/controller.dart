/// Everything the editor knows. No browser imports, so it is unit-testable.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'plan.dart';
import 'styles.dart';

const loudnessStep = 0.05;

/// A loaded clip or voiceover. [handle] is the browser's own data for it.
class MediaItem {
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

class Provider {
  Provider.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      label = json['label'] as String,
      ready = json['ready'] == true,
      needsKey = json['needsKey'] == true,
      note = '${json['note'] ?? ''}',
      models = [for (final m in json['models'] as List? ?? []) '$m'];

  final String id;
  final String label;
  final bool ready;
  final bool needsKey;
  final String note;
  final List<String> models;
}

class RuleHit {
  const RuleHit(this.blocked, this.found, this.why);
  final bool blocked;
  final String found;
  final String why;
}

/// Calls the local server. Throws an exception whose text is safe to show.
typedef ApiCall = Future<dynamic> Function(String path, [Object? body]);

class EditorController extends ChangeNotifier {
  EditorController(this._api);

  final ApiCall _api;

  /// The skill in use: how the AI edits, how text looks, which rules apply.
  VideoStyle style = videoStyles.first;

  /// The skill the current shots were cut with, or null before any Start.
  VideoStyle? cutStyle;

  /// True when the shots still follow a skill that is no longer chosen.
  bool get needsRecut =>
      segments.isNotEmpty && cutStyle != null && cutStyle != style;

  List<Provider> providers = [];
  String providerId = 'claude';
  String model = '';
  String apiKey = '';

  final List<MediaItem> clips = [];
  MediaItem? voice;
  String script = '';

  List<Segment> segments = [];
  TitleText title = const TitleText();
  List<String> lines = [];
  int? selected;

  List<String> notes = [];
  List<RuleHit> ruleHits = [];
  String? checkError;

  /// What is happening now, or null when idle.
  String? busy;

  /// Where the last export went, until something changes.
  String? saved;
  String? error;

  final List<List<Segment>> _undo = [];
  Timer? _checkTimer;
  int _checkRun = 0;
  List<CaptionCue>? _cues;

  Provider? get provider =>
      providers.where((p) => p.id == providerId).firstOrNull;
  bool get canUndo => _undo.isNotEmpty;
  double get clipsLength => totalLength(segments);
  double get duration =>
      segments.isEmpty ? 0 : max(clipsLength, voice?.duration ?? 0);

  /// Why Start is unavailable, or null when everything is ready.
  String? get missing {
    final p = provider;
    if (busy != null) return busy;
    if (p == null) return 'Connecting to the local server';
    if (!p.ready) return p.note;
    if (p.needsKey && apiKey.trim().isEmpty) return 'Add your ${p.label} key';
    if (p.models.isNotEmpty && model.isEmpty) return 'Choose a local model';
    if (clips.isEmpty) return 'Add your clips';
    if (script.trim().isEmpty) return 'Add your script';
    return null;
  }

  bool get clipsHaveSpeech =>
      clips.any((c) => voicedRanges(c.loudness, loudnessStep).isNotEmpty);

  /// How loud the timeline is, from the voiceover or the clips.
  List<double> get loudness =>
      voice?.loudness ??
      timelineLoudness(segments, [
        for (final c in clips) c.loudness,
      ], loudnessStep);

  /// Parts of the timeline with speech, from the voiceover or the clips.
  List<(double, double)> get voiced {
    final ranges = voicedRanges(loudness, loudnessStep);
    return ranges.isEmpty && duration > 0 ? [(0, duration)] : ranges;
  }

  List<CaptionCue> get cues => _cues ??= buildCaptions(lines, voiced);

  void _changed() {
    saved = null;
    _cues = null;
    notifyListeners();
  }

  Future<void> loadProviders() async {
    try {
      providers = [
        for (final p in await _api('/api/providers') as List)
          Provider.fromJson(p as Map<String, dynamic>),
      ];
      error = null;
      if (provider?.ready != true) {
        providerId =
            providers.where((p) => p.ready).firstOrNull?.id ?? providerId;
      }
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  /// Text changes look at once. Shots stay as they are until the next Start.
  void chooseStyle(VideoStyle value) {
    if (busy != null || value == style) return;
    style = value;
    _changed();
    unawaited(checkRules());
  }

  void chooseProvider(String id) {
    providerId = id;
    model = provider?.models.firstOrNull ?? '';
    notifyListeners();
  }

  void setModel(String value) {
    model = value;
    notifyListeners();
  }

  void setApiKey(String value) {
    apiKey = value;
    notifyListeners();
  }

  /// Loads files one at a time and keeps the good ones if another fails.
  Future<void> addMedia(
    List<Future<MediaItem> Function()> loaders, {
    required bool asVoice,
  }) async {
    if (loaders.isEmpty || busy != null) return;
    error = null;
    final failures = <String>[];
    for (final (i, load) in loaders.indexed) {
      busy = loaders.length == 1
          ? 'Reading file'
          : 'Reading file ${i + 1} of ${loaders.length}';
      notifyListeners();
      try {
        final item = await load();
        asVoice ? voice = item : clips.add(item);
      } catch (e) {
        failures.add('$e');
      }
    }
    busy = null;
    error = failures.isEmpty ? null : failures.join('\n');
    _changed();
  }

  void removeVoice() {
    voice = null;
    _changed();
  }

  void removeClip(int index) {
    clips.removeAt(index);
    segments = [
      for (final s in segments)
        if (s.media != index)
          Segment(
            media: s.media > index ? s.media - 1 : s.media,
            start: s.start,
            end: s.end,
          ),
    ];
    // Older steps point at clip numbers that no longer exist.
    _undo.clear();
    selected = null;
    _changed();
  }

  void setScript(String value) {
    script = value;
    _scheduleCheck();
    notifyListeners();
  }

  void setTitle(TitleText value) {
    title = value;
    _scheduleCheck();
    _changed();
  }

  void setLines(String value) {
    lines = [
      for (final line in value.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    _scheduleCheck();
    _changed();
  }

  Future<void> start() async {
    if (missing != null) return;
    final asked = provider!;
    final usedScript = script;
    final usedStyle = style;
    busy = '${asked.label} is planning the edit';
    error = null;
    notifyListeners();
    try {
      final reply = await _api('/api/plan', {
        'style': usedStyle.id,
        'provider': asked.id,
        'model': model,
        'apiKey': apiKey,
        'script': usedScript,
        'voiceSeconds': voice?.duration,
        'clips': [
          for (final c in clips)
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
      final durations = [for (final c in clips) c.duration];
      final plan = EditPlan.fromJson(
        reply as Map<String, dynamic>,
        durations,
        usedScript,
      );
      if (plan.segments.isEmpty) {
        throw Exception('The AI did not choose any usable shots. Try again.');
      }
      if (segments.isNotEmpty) _undo.add(segments);
      final silent = voice == null && !clipsHaveSpeech;
      if (voice == null && !silent) {
        segments = plan.segments;
      } else {
        final target = voice?.duration ?? readingSeconds(plan.captionLines);
        final heard = silent
            ? <(double, double)>[]
            : voicedRanges(voice!.loudness, loudnessStep);
        final cues = buildCaptions(
          plan.captionLines,
          heard.isEmpty ? [(0, target)] : heard,
        );
        segments = alignToLines(
          plan.segments,
          plan.shotLines,
          lineStarts(plan.captionLines, cues),
          durations,
          target,
        );
      }
      cutStyle = usedStyle;
      title = plan.title;
      lines = plan.captionLines;
      selected = null;
      final extra = wordsNotInScript(usedScript, lines);
      notes = [
        if (silent)
          'No speech found in these clips, so captions are paced for reading. '
              'Add a voiceover to time them to a voice.',
        if (extra.isNotEmpty)
          'These caption words differ from your script: '
              '${extra.toSet().join(', ')}',
        ...plan.warnings,
      ];
    } catch (e) {
      error = '$e'.replaceFirst('Exception: ', '');
    }
    busy = null;
    _changed();
    if (error == null) await checkRules();
  }

  void _scheduleCheck() {
    _checkTimer?.cancel();
    _checkTimer = Timer(const Duration(milliseconds: 700), checkRules);
  }

  /// Checks the script and everything shown on screen against the skill rules.
  Future<void> checkRules() async {
    _checkTimer?.cancel();
    final run = ++_checkRun;
    final text = [
      script,
      title.brand,
      title.product,
      title.ingredients,
      ...lines,
    ].join('\n');
    try {
      final hits =
          await _api('/api/check', {'style': style.id, 'text': text}) as List;
      if (run != _checkRun) return;
      final seen = <String>{};
      ruleHits = [
        for (final h in hits.cast<Map<String, dynamic>>())
          if (seen.add('${h['found']}'.toLowerCase()))
            RuleHit(h['level'] == 'BLOCK', '${h['found']}', '${h['why']}'),
      ];
      checkError = null;
    } catch (e) {
      if (run != _checkRun) return;
      checkError = 'The rule check did not run: $e';
    }
    notifyListeners();
  }

  void select(int? index) {
    selected = index;
    notifyListeners();
  }

  void beginEdit() {
    _undo.add(segments);
    if (_undo.length > 50) _undo.removeAt(0);
  }

  void undo() {
    if (_undo.isEmpty) return;
    segments = _undo.removeLast();
    selected = null;
    _changed();
  }

  void addToTimeline(int media) {
    beginEdit();
    segments = [
      ...segments,
      Segment(media: media, start: 0, end: clips[media].duration),
    ];
    _changed();
  }

  void deleteSelected() {
    final i = selected;
    if (i == null) return;
    beginEdit();
    segments = [...segments]..removeAt(i);
    selected = null;
    _changed();
  }

  void moveSelected(int by) {
    final i = selected;
    if (i == null || i + by < 0 || i + by >= segments.length) return;
    beginEdit();
    final next = [...segments];
    next.insert(i + by, next.removeAt(i));
    segments = next;
    selected = i + by;
    _changed();
  }

  /// Cuts the shot under [time] in two, unless a piece would be too short.
  void splitAt(double time) {
    if (time >= clipsLength) return;
    final (i, begins) = shotAt(segments, time);
    if (i < 0) return;
    final s = segments[i];
    final cut = s.start + time - begins;
    if (cut - s.start < minSegmentSeconds || s.end - cut < minSegmentSeconds) {
      return;
    }
    beginEdit();
    segments = [...segments]
      ..replaceRange(i, i + 1, [s.copyWith(end: cut), s.copyWith(start: cut)]);
    selected = i + 1;
    _changed();
  }

  /// Moves one edge by [seconds]. Call [beginEdit] once when the drag starts.
  void trim(int index, double seconds, {required bool left}) {
    final s = segments[index];
    final next = [...segments];
    next[index] = left
        ? s.copyWith(
            start: (s.start + seconds).clamp(0, s.end - minSegmentSeconds),
          )
        : s.copyWith(
            end: (s.end + seconds).clamp(
              s.start + minSegmentSeconds,
              max(s.start + minSegmentSeconds, clips[s.media].duration),
            ),
          );
    segments = next;
    _changed();
  }

  void setBusy(String? value) {
    busy = value;
    if (value != null) saved = null;
    notifyListeners();
  }

  void setSaved(String value) {
    saved = value;
    notifyListeners();
  }

  void setError(String? value) {
    error = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _checkTimer?.cancel();
    super.dispose();
  }
}
