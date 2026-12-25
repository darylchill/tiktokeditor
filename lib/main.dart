import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'features/editor/notifier.dart';
import 'services/api.dart';
import 'services/browser/api.dart';
import 'services/browser/file_drop.dart';
import 'services/browser/leave_warning.dart';
import 'services/browser/media_picker.dart';
import 'services/browser/player.dart';
import 'services/browser/video_exporter.dart';
import 'services/file_drop.dart';
import 'services/media_picker.dart';
import 'services/player.dart';
import 'services/video_exporter.dart';

/// 20261224 - Connects the browser services and starts the app.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer(
    overrides: [
      apiProvider.overrideWithValue(callServer),
      fileDropProvider.overrideWithValue(BrowserFileDrop()),
      mediaPickerProvider.overrideWithValue(BrowserMediaPicker()),
      playerProvider.overrideWithValue(BrowserPlayer()),
      videoExporterProvider.overrideWithValue(BrowserVideoExporter()),
    ],
  );
  final editor = container.read(editorProvider.notifier)..loadAis();
  warnBeforeLeaving(() => editor.hasWork);
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const TikTokEditorApp(),
    ),
  );
}
