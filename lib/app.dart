import 'package:material_ui/material_ui.dart';

import 'config/theme.dart';
import 'features/editor/screen.dart';

/// 20261224 - The app: one theme around one screen.
class TikTokEditorApp extends StatelessWidget {
  /// 20261224 - Creates the app. It needs a provider scope above it.
  const TikTokEditorApp({super.key});

  /// 20261224 - Opens straight into the editor.
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'tiktokeditor',
    debugShowCheckedModeBanner: false,
    theme: editorTheme,
    home: const EditorScreen(),
  );
}
