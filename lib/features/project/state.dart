import '../../config/video_styles.dart';
import '../ai/state.dart';
import 'models/edit.dart';
import 'models/media_item.dart';
import 'models/rule_hit.dart';
import 'models/segment.dart';

/// 20261224 - Where a project stands, as shown on its tab.
enum ProjectStatus { empty, ready, working, failed, review, edited, saved }

/// 20261225 - Who picked the style. Start asks the AI only when it is [none].
enum StyleSource { none, suggested, chosen }

/// 20261224 - One project: its edit, script, style, and what is happening to it.
class ProjectState {
  /// 20261224 - Creates a project; only its tab [number] is required.
  ProjectState({
    required this.number,
    Edit? edit,
    this.script = '',
    this.request = '',
    this.examples = const [],
    VideoStyle? style,
    this.styleSource = StyleSource.none,
    this.styleReason,
    this.draft,
    this.cutStyle,
    this.selected,
    this.undoSteps = const [],
    this.notes = const [],
    this.ruleHits = const [],
    this.checkError,
    this.busy,
    this.saved,
    this.error,
  }) : edit = edit ?? Edit(),
       style = style ?? defaultStyle;

  final int number;
  final Edit edit;
  final String script;

  /// What the person wants, in their own words. May be empty.
  final String request;

  /// Videos whose editing should be copied. They are never in the video.
  final List<MediaItem> examples;

  /// The style in use: how the AI edits, how text looks, which rules apply.
  final VideoStyle style;
  final StyleSource styleSource;

  /// Why the AI suggested the style, or null when it didn't.
  final String? styleReason;

  /// A new style the AI wrote, waiting for a review.
  final Map<String, dynamic>? draft;

  /// The skill the current shots were cut with, or null before any Start.
  final VideoStyle? cutStyle;

  /// The shot chosen on the timeline.
  final int? selected;

  /// Earlier shot lists, newest last.
  final List<List<Segment>> undoSteps;

  final List<String> notes;
  final List<RuleHit> ruleHits;
  final String? checkError;

  /// What is happening now, or null when idle.
  final String? busy;

  /// Where the last export went, until something changes.
  final String? saved;
  final String? error;

  /// 20261224 - The tab's name, with the brand or product once known.
  String get name {
    final title = edit.title;
    final about = title.brand.isNotEmpty ? title.brand : title.product;
    return about.isEmpty ? 'Project $number' : 'Project $number: $about';
  }

  /// 20261224 - The exported video's name, from the brand and product. The
  /// server accepts only small letters, digits and dashes.
  String get fileName {
    final name = '${edit.title.brand} ${edit.title.product}'
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (name.isEmpty) return 'project-$number';
    return name.length > 60 ? name.substring(0, 60) : name;
  }

  /// 20261224 - True when closing the project would lose something.
  bool get hasWork =>
      edit.clips.isNotEmpty ||
      examples.isNotEmpty ||
      script.trim() != '' ||
      request.trim() != '';

  /// 20261224 - True when there is a shot change to take back.
  bool get canUndo => undoSteps.isNotEmpty;

  /// True when the shots still follow a skill that is no longer chosen.
  bool get needsRecut =>
      edit.segments.isNotEmpty && cutStyle != null && cutStyle != style;

  /// 20261224 - True when the text breaks a rule or could not be checked.
  bool get blocked => checkError != null || ruleHits.any((h) => h.blocked);

  /// 20261224 - True when Export all may take it without anyone looking first.
  bool get canExport =>
      busy == null &&
      edit.duration > 0 &&
      saved == null &&
      !needsRecut &&
      !blocked;

  /// 20261225 - True when the AI has something to suggest a style from.
  bool canSuggest(AiState ai) => busy == null && ai.missing == null && hasWork;

  /// Why Start is unavailable, or null when everything is ready.
  String? missing(AiState ai) {
    if (busy != null) return busy;
    if (ai.missing case final reason?) return reason;
    if (edit.clips.isEmpty) return 'Add your clips';
    if (script.trim().isEmpty) return 'Add your script';
    if (draft != null) return 'Review the new style';
    return null;
  }

  /// Finished edits are left alone, so the queue never undoes hand changes.
  /// Another style afterwards asks for a new cut.
  bool canEdit(AiState ai) =>
      missing(ai) == null && (edit.segments.isEmpty || needsRecut);

  /// 20261224 - Sums the project up in one [ProjectStatus], most urgent first.
  ProjectStatus status(AiState ai) {
    if (busy != null) return ProjectStatus.working;
    if (error != null) return ProjectStatus.failed;
    if (draft != null) return ProjectStatus.review;
    if (saved != null) return ProjectStatus.saved;
    if (edit.segments.isNotEmpty) {
      return blocked || needsRecut
          ? ProjectStatus.review
          : ProjectStatus.edited;
    }
    return missing(ai) == null ? ProjectStatus.ready : ProjectStatus.empty;
  }

  /// 20261224 - Copies the project. Nullable values take a function, so
  /// `() => null` clears them and leaving them out keeps them.
  ProjectState copyWith({
    Edit? edit,
    String? script,
    String? request,
    List<MediaItem>? examples,
    VideoStyle? style,
    StyleSource? styleSource,
    String? Function()? styleReason,
    Map<String, dynamic>? Function()? draft,
    VideoStyle? cutStyle,
    int? Function()? selected,
    List<List<Segment>>? undoSteps,
    List<String>? notes,
    List<RuleHit>? ruleHits,
    String? Function()? checkError,
    String? Function()? busy,
    String? Function()? saved,
    String? Function()? error,
  }) => ProjectState(
    number: number,
    edit: edit ?? this.edit,
    script: script ?? this.script,
    request: request ?? this.request,
    examples: examples ?? this.examples,
    style: style ?? this.style,
    styleSource: styleSource ?? this.styleSource,
    styleReason: styleReason == null ? this.styleReason : styleReason(),
    draft: draft == null ? this.draft : draft(),
    cutStyle: cutStyle ?? this.cutStyle,
    selected: selected == null ? this.selected : selected(),
    undoSteps: undoSteps ?? this.undoSteps,
    notes: notes ?? this.notes,
    ruleHits: ruleHits ?? this.ruleHits,
    checkError: checkError == null ? this.checkError : checkError(),
    busy: busy == null ? this.busy : busy(),
    saved: saved == null ? this.saved : saved(),
    error: error == null ? this.error : error(),
  );
}
