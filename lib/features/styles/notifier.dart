import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/video_styles.dart';
import '../../services/api.dart';

/// 20261225 - Provides every style that can be suggested or chosen.
final stylesProvider = NotifierProvider<StylesNotifier, List<VideoStyle>>(
  StylesNotifier.new,
);

/// 20261225 - Holds the app's own styles and the ones learned from examples.
class StylesNotifier extends Notifier<List<VideoStyle>> {
  /// 20261225 - Starts with the app's own styles until [load] has run.
  @override
  List<VideoStyle> build() => videoStyles;

  /// 20261225 - Gets the learned styles from the server.
  Future<void> load() async {
    final learned = await ref.read(apiProvider)('/api/styles') as List;
    if (!ref.mounted) return;
    state = [
      ...videoStyles,
      for (final s in learned.cast<Map<String, dynamic>>())
        VideoStyle.fromJson(s),
    ];
  }

  /// 20261225 - Finds a style by name. One saved in another window is not known
  /// here yet, so the list is loaded again before giving up.
  Future<VideoStyle> find(String id) async {
    VideoStyle? known() => state.where((s) => s.id == id).firstOrNull;
    if (known() == null) await load();
    return known() ?? (throw Exception('There is no style called $id.'));
  }

  /// 20261225 - Saves a reviewed [draft] and returns the style it became.
  Future<VideoStyle> save(Map<String, dynamic> draft) async {
    final saved = VideoStyle.fromJson(
      await ref.read(apiProvider)('/api/styles', draft) as Map<String, dynamic>,
    );
    if (ref.mounted) state = [...state, saved];
    return saved;
  }
}
