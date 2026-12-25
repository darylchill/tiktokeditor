/// Finds, saves and checks the styles kept in the skills folder.
library;

import 'dart:convert';
import 'dart:io';

import '../config/video_styles.dart';
import 'ai.dart';

/// 20261225 - The styles that come with the app, and the ones learned from
/// example videos. A style is always looked up by name, never by path.
class StyleStore {
  /// 20261225 - Keeps styles in [root], one folder each.
  StyleStore(this.root);

  final Directory root;

  /// 20261225 - Every style, the app's own first. A learned one is a folder with
  /// a style.json. Damaged ones are skipped, so they cannot hide the rest.
  Future<List<VideoStyle>> all() async {
    final learned = <VideoStyle>[];
    if (await root.exists()) {
      await for (final folder in root.list()) {
        final file = File('${folder.path}/style.json');
        if (!await file.exists()) continue;
        try {
          final style = VideoStyle.fromJson(
            jsonDecode(await file.readAsString()) as Map<String, dynamic>,
          );
          final name = folder.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
          if (style.skillFolder != name || videoStyles.contains(style)) {
            throw const FormatException('The folder and name do not match.');
          }
          learned.add(style);
        } catch (error) {
          stderr.writeln('Skipped ${file.path}: $error');
        }
      }
    }
    learned.sort((a, b) => a.id.compareTo(b.id));
    return [...videoStyles, ...learned];
  }

  /// 20261225 - Finds one style, or null when there is none called [id].
  Future<VideoStyle?> byId(Object? id) async =>
      styleById(id) ?? (await all()).where((s) => s.id == id).firstOrNull;

  /// 20261225 - Saves a reviewed draft as a new skill. Never replaces one.
  Future<VideoStyle> save(Map<String, dynamic> draft) async {
    final VideoStyle style;
    try {
      style = VideoStyle.fromJson(draft);
    } on FormatException catch (error) {
      throw AiException(error.message);
    }
    final guide = readGuide(draft);
    final folder = Directory('${root.path}/${style.skillFolder}');
    if (videoStyles.contains(style) || await folder.exists()) {
      throw AiException(
        'There is already a style called ${style.id}. Choose another name.',
      );
    }
    // Built aside, so a failed save never leaves half a style.
    final work = await root.createTemp('.new-style-');
    try {
      await Directory('${work.path}/references').create();
      await File('${work.path}/SKILL.md').writeAsString(_skill(style));
      await File('${work.path}/references/style-guide.md')
          .writeAsString('# Style guide\n\n$guide\n');
      await File('${work.path}/style.json').writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(style.toJson())}\n',
      );
      await work.rename(folder.path);
    } on FileSystemException catch (error) {
      if (await work.exists()) await work.delete(recursive: true);
      throw AiException(
        'The style could not be saved: '
        '${error.osError?.message ?? error.message}.',
      );
    }
    return style;
  }

  /// 20261225 - The main file of a learned skill, for Claude Code and the app.
  String _skill(VideoStyle style) {
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final rules = '../${style.rulesFolder}';
    return '''
---
name: ${style.skillFolder}
description: ${jsonEncode('Plan and edit vertical videos in the "${style.id}" style. ${style.summary} Use when the user names this style or asks for a video like that.')}
---

# ${style.id} style

${style.summary}

Learned from example videos on $day by an AI that saw still frames only, so the pace is an estimate.

## Choosing shots

${style.planning}

## Opening title

${style.titleRule}

## Rules

- Follow `references/style-guide.md` for the look and feel.
- Follow `$rules/references/content-rules.md`. It wins over this style.
- Check all text with `$rules/scripts/check_claims.py`.
- Copy how the examples are edited, never their words, claims, names or logos.
''';
  }

  /// 20261225 - Everything the AI is told about a style.
  Future<String> skillText(VideoStyle style) async {
    try {
      return (await Future.wait([
        for (final path in [
          '${style.skillFolder}/SKILL.md',
          '${style.skillFolder}/references/style-guide.md',
          '${style.rulesFolder}/references/content-rules.md',
        ])
          File('${root.path}/$path').readAsString(),
      ])).join('\n\n');
    } on FileSystemException {
      throw AiException(
        'The ${style.id} skill was not found in '
        '${root.path}/${style.skillFolder}.',
      );
    }
  }

  /// Runs the skill's own checker, so the app and the skill never disagree.
  Future<List<Map<String, String>>> checkClaims(
    VideoStyle style,
    String text,
  ) async {
    if (text.trim().isEmpty) return [];
    final Process process;
    try {
      process = await Process.start('python3', [
        '-I',
        '-X',
        'utf8',
        '${root.path}/${style.rulesFolder}/scripts/check_claims.py',
      ]);
    } on ProcessException {
      throw AiException('Python 3 is needed for the rule check.');
    }
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    process.stdin.add(utf8.encode(text));
    await process.stdin.close();
    // 0 = clean, 1 = something was blocked. Python also exits 1 on a crash.
    final code = await process.exitCode;
    if (code > 1 || (await errors).isNotEmpty) {
      throw AiException('The rule check could not run.');
    }
    final pattern = RegExp(r'^(BLOCK|REVIEW) line \d+: "(.*)" - (.*)$');
    return [
      for (final line in const LineSplitter().convert(await output))
        if (pattern.firstMatch(line) case final m?)
          {'level': m[1]!, 'found': m[2]!, 'why': m[3]!},
    ];
  }
}

/// 20261225 - The style guide in a draft, which the style itself doesn't hold.
String readGuide(Map<String, dynamic> draft) {
  final guide = '${draft['guide'] ?? ''}'.trim();
  if (guide.isEmpty) throw AiException('The style has no guide.');
  return guide.length > 6000 ? guide.substring(0, 6000) : guide;
}
