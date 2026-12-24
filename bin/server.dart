import 'dart:io';

import 'package:tiktokeditor/src/server.dart';
import 'package:tiktokeditor/src/version.dart';

/// From the project folder: dart run bin/server.dart
/// A release sets WEB_DIR and STYLE_SKILLS_DIR to its own folders.
Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final webRoot = Directory(env['WEB_DIR'] ?? 'build/web');
  if (!File('${webRoot.path}/index.html').existsSync()) {
    stderr.writeln('Build the app first: ./start.sh does this for you.');
    exit(1);
  }
  final server = EditorServer(
    webRoot: webRoot,
    skillsRoot: Directory(env['STYLE_SKILLS_DIR'] ?? '../.claude/skills'),
    // Outside the project, so updates and clean-ups never touch the videos.
    exportsRoot: Directory(
      env['EXPORTS_DIR'] ?? '${env['HOME'] ?? '.'}/Movies/tiktokeditor',
    ),
  );
  final port = int.parse(env['PORT'] ?? '7077');
  try {
    await server.start(port);
  } on SocketException {
    stderr.writeln('Port $port is in use. Is tiktokeditor already open?');
    exit(1);
  }
  stdout.writeln(
    'tiktokeditor $appVersion is running at http://localhost:$port',
  );
}
