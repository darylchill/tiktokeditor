import 'models/ai_option.dart';

/// 20261224 - Which AI edits, shared by every open project.
class AiState {
  /// 20261224 - Starts with no options until the server has answered.
  const AiState({
    this.options = const [],
    this.optionId = 'claude',
    this.model = '',
    this.apiKey = '',
  });

  final List<AiOption> options;
  final String optionId;
  final String model;

  /// Kept in memory only.
  final String apiKey;

  /// 20261224 - The chosen AI, or null while the list is still loading.
  AiOption? get option => options.where((o) => o.id == optionId).firstOrNull;

  /// 20261224 - Why this AI cannot be used yet, or null when it can.
  String? get missing {
    final o = option;
    if (o == null) return 'Connecting to the local server';
    if (!o.ready) return o.note;
    if (o.needsKey && apiKey.trim().isEmpty) return 'Add your ${o.label} key';
    if (o.models.isNotEmpty && model.isEmpty) return 'Choose a local model';
    return null;
  }

  /// 20261224 - How many edits this AI should work on together. The browser
  /// allows six connections to the server, so four leaves room for checks and
  /// saving. A local model shares this Mac's memory, and edits waiting behind
  /// each other could pass the server's time limit, so it gets one.
  int get editsAtOnce => optionId == 'ollama' ? 1 : 4;

  /// 20261224 - Copies the choice with some values replaced.
  AiState copyWith({
    List<AiOption>? options,
    String? optionId,
    String? model,
    String? apiKey,
  }) => AiState(
    options: options ?? this.options,
    optionId: optionId ?? this.optionId,
    model: model ?? this.model,
    apiKey: apiKey ?? this.apiKey,
  );
}
