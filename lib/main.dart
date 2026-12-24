import 'package:material_ui/material_ui.dart';

import 'src/browser.dart';
import 'src/controller.dart';
import 'src/editor_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = EditorController(callServer)..loadProviders();
  runApp(
    TikTokEditor(
      controller: controller,
      player: Player(controller),
      clipPicker: FilePicker(controller, asVoice: false),
      voicePicker: FilePicker(controller, asVoice: true),
    ),
  );
}
