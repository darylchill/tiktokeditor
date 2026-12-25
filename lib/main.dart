import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'features/editor/notifier.dart';
import 'features/editor/saving.dart';
import 'services/api.dart';
import 'services/browser/api.dart';
import 'services/browser/file_drop.dart';
import 'services/browser/leave_warning.dart';
import 'services/browser/link_opener.dart';
import 'services/browser/media_picker.dart';
import 'services/browser/player.dart';
import 'services/browser/project_storage.dart';
import 'services/browser/video_exporter.dart';
import 'services/file_drop.dart';
import 'services/link_opener.dart';
import 'services/media_picker.dart';
import 'services/player.dart';
import 'services/project_storage.dart';
import 'services/video_exporter.dart';

/// 20261224 - Connects the browser services and starts the app.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer(
    overrides: [
      apiProvider.overrideWithValue(callServer),
      fileDropProvider.overrideWithValue(BrowserFileDrop()),
      linkOpenerProvider.overrideWithValue(openLink),
      mediaPickerProvider.overrideWithValue(BrowserMediaPicker()),
      playerProvider.overrideWithValue(BrowserPlayer()),
      projectStorageProvider.overrideWithValue(BrowserProjectStorage()),
      videoExporterProvider.overrideWithValue(BrowserVideoExporter()),
    ],
  );
  // Listened to here, so saving goes on whatever is on screen.
  container.listen(savingProvider, (_, _) {});
  final saving = container.read(savingProvider.notifier);
  // The projects come first: loading the AIs shows a failure on the open one.
  saving.restore().whenComplete(
    container.read(editorProvider.notifier).loadAis,
  );
  warnBeforeLeaving(() => saving.wouldLoseWork);
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const TikTokEditorApp(),
    ),
  );
}
