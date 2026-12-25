import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/api.dart';
import 'models/ai_option.dart';
import 'state.dart';

/// 20261224 - Provides the one AI choice and key used by every project.
final aiProvider = NotifierProvider<AiNotifier, AiState>(AiNotifier.new);

/// 20261224 - Loads the available AIs and keeps the person's choice.
class AiNotifier extends Notifier<AiState> {
  /// 20261224 - Starts empty; [load] fills the list.
  @override
  AiState build() => const AiState();

  /// 20261224 - Asks the server which AIs are ready. A failure is thrown and
  /// keeps the earlier list, so the caller can show it without losing the choice.
  /// An AI that still needs a key or a model is never chosen for the person.
  Future<void> load() async {
    final reply = await ref.read(apiProvider)('/api/providers') as List;
    if (!ref.mounted) return;
    final next = state.copyWith(
      options: [
        for (final o in reply) AiOption.fromJson(o as Map<String, dynamic>),
      ],
    );
    state = next.option?.ready == true
        ? next
        : next.copyWith(
            optionId: next.options
                .where((o) => o.ready && !o.needsKey && o.models.isEmpty)
                .firstOrNull
                ?.id,
          );
  }

  /// 20261224 - Switches AI and starts with its first model, if it has any.
  void choose(String id) {
    final next = state.copyWith(optionId: id);
    state = next.copyWith(model: next.option?.models.firstOrNull ?? '');
  }

  /// 20261224 - Chooses one of the AI's own models.
  void setModel(String value) => state = state.copyWith(model: value);

  /// 20261224 - Keeps the key for this visit only.
  void setApiKey(String value) => state = state.copyWith(apiKey: value);
}
