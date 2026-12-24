import 'dart:io';

import 'package:tiktokeditor/src/server.dart';

/// Run from the project folder: dart run bin/server.dart
Future<void> main(List<String> args) async {
  final webRoot = Directory('build/web');
  if (!File('${webRoot.path}/index.html').existsSync()) {
    stderr.writeln('Build the app first: ./start.sh does this for you.');
    exit(1);
  }
  final server = EditorServer(
    webRoot: webRoot,
    skillsRoot: Directory(
      Platform.environment['STYLE_SKILLS_DIR'] ?? '../.claude/skills',
    ),
    exportsRoot: Directory('exports'),
  );
  final port = int.parse(Platform.environment['PORT'] ?? '7077');
  try {
    await server.start(port);
  } on SocketException {
    stderr.writeln('Port $port is in use. Is tiktokeditor already open?');
    exit(1);
  }
  stdout.writeln('tiktokeditor is running at http://localhost:$port');
}
