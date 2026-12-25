/// Turns a project into JSON and back, so it can outlive the page. Media is
/// referred to by the id the storage gave it.
library;

import '../../config/video_styles.dart';
import 'models/edit.dart';
import 'models/media_item.dart';
import 'models/rule_hit.dart';
import 'models/segment.dart';
import 'models/title_text.dart';
import 'state.dart';

/// 20261225 - Every file a project uses.
Iterable<MediaItem> mediaOf(ProjectState p) => [
  ...p.edit.clips,
  ?p.edit.voice,
  ...p.examples,
];

/// 20261225 - Describes the project. [idOf] answers null for media that could
/// not be stored; its name is kept, so the loss can be explained later. Work
/// under way, errors and the chosen shot are left out.
Map<String, dynamic> projectToJson(
  ProjectState p,
  int? Function(MediaItem) idOf,
) {
  Map<String, dynamic> media(MediaItem m) => {'id': idOf(m), 'name': m.name};
  final voice = p.edit.voice;
  final title = p.edit.title;
  return {
    'number': p.number,
    'script': p.script,
    'request': p.request,
    'examples': [for (final e in p.examples) media(e)],
    'style': p.style.toJson(),
    'styleSource': p.styleSource.name,
    'styleReason': p.styleReason,
    'draft': p.draft,
    'cutStyle': p.cutStyle?.toJson(),
    'clips': [for (final c in p.edit.clips) media(c)],
    'voice': voice == null ? null : media(voice),
    'shots': _shotsToJson(p.edit.segments),
    'title': [title.brand, title.product, title.ingredients],
    'lines': p.edit.lines,
    'undo': [for (final step in p.undoSteps) _shotsToJson(step)],
    'notes': p.notes,
    'ruleHits': [
      for (final h in p.ruleHits) [h.blocked, h.found, h.why],
    ],
    'checkError': p.checkError,
    'saved': p.saved,
  };
}

/// 20261225 - The media of a saved project, as id, name and whether it is the
/// voiceover.
Iterable<({int? id, String name, bool asVoice})> savedMedia(
  Map<String, dynamic> json,
) => [
  for (final key in ['clips', 'voice', 'examples'])
    for (final m in key == 'voice' ? [?json[key]] : json[key] as List? ?? [])
      (id: _id(m), name: '${(m as Map)['name']}', asVoice: key == 'voice'),
];

int? _id(Object? media) => ((media as Map)['id'] as num?)?.toInt();

/// 20261225 - Rebuilds a project from [projectToJson]. Media that [find] does
/// not know is left out, with its shots. Throws when the JSON is damaged.
ProjectState projectFromJson(
  Map<String, dynamic> json,
  MediaItem? Function(int? id) find,
) {
  List<dynamic> list(String key) => json[key] as List? ?? const [];
  final clips = [for (final c in list('clips')) find(_id(c))];
  // 20261225 - Shots count the clips, so a missing one renumbers those after it.
  final numbers = <int, int>{};
  for (final (i, clip) in clips.indexed) {
    if (clip != null) numbers[i] = numbers.length;
  }
  List<Segment> shots(Object? saved) => [
    for (final s in saved as List? ?? const [])
      if (_shotFromJson(s as List, clips.length) case final shot
          when numbers.containsKey(shot.media))
        shot.copyWith(media: numbers[shot.media]),
  ];
  final title = json['title'] as List? ?? const ['', '', ''];
  return ProjectState(
    number: (json['number'] as num).toInt(),
    script: json['script'] as String? ?? '',
    request: json['request'] as String? ?? '',
    examples: [for (final e in list('examples')) ?find(_id(e))],
    style: _style(json['style']),
    styleSource: StyleSource.values.byName(
      json['styleSource'] as String? ?? StyleSource.none.name,
    ),
    styleReason: json['styleReason'] as String?,
    draft: json['draft'] as Map<String, dynamic>?,
    cutStyle: _style(json['cutStyle']),
    edit: Edit(
      clips: [...clips.nonNulls],
      voice: json['voice'] == null ? null : find(_id(json['voice'])),
      segments: shots(json['shots']),
      title: TitleText(
        brand: title[0] as String,
        product: title[1] as String,
        ingredients: title[2] as String,
      ),
      lines: [for (final line in list('lines')) line as String],
    ),
    // Older steps may point at clips that no longer exist.
    undoSteps: clips.contains(null)
        ? const []
        : [for (final step in list('undo')) shots(step)],
    notes: [for (final note in list('notes')) note as String],
    ruleHits: [
      for (final h in list('ruleHits').cast<List>())
        RuleHit(h[0] as bool, h[1] as String, h[2] as String),
    ],
    checkError: json['checkError'] as String?,
    saved: json['saved'] as String?,
  );
}

List<List<num>> _shotsToJson(List<Segment> shots) => [
  for (final s in shots) [s.media, s.start, s.end, s.line, s.speed],
];

/// 20261225 - Reads one shot, which must point at one of the [clips].
Segment _shotFromJson(List<dynamic> json, int clips) {
  final [media, start, end, line, speed] = json.cast<num>();
  if (media < 0 || media >= clips) throw FormatException('No clip $media.');
  return Segment(
    media: media.toInt(),
    start: start.toDouble(),
    end: end.toDouble(),
    line: line.toInt(),
    speed: speed.toDouble(),
  );
}

/// 20261225 - The app's own style of that name, or a learned one as it was. Its
/// rules always come from the app, as [VideoStyle.fromJson] makes sure.
VideoStyle? _style(Object? json) => json is Map<String, dynamic>
    ? styleById(json['id']) ?? VideoStyle.fromJson(json)
    : null;
