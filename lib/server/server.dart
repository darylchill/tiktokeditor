/// Local web server: serves the built app and the small AI API.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'ai.dart';
import '../config/video_styles.dart';

const _maxBody = 40 * 1024 * 1024;
const _maxVideo = 2 * 1024 * 1024 * 1024;

class EditorServer {
  EditorServer({
    required this.webRoot,
    required this.skillsRoot,
    required this.exportsRoot,
  });

  final Directory webRoot;

  /// The folder that holds every style skill.
  final Directory skillsRoot;

  /// Finished videos go here, in one folder per skill.
  final Directory exportsRoot;
  late final HttpServer _http;

  int get port => _http.port;

  Future<void> start(int port) async {
    // Loopback only, so nothing else on the network can use the AI accounts.
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _http.listen(_handle);
  }

  Future<void> stop() => _http.close(force: true);

  /// Blocks other websites from calling this server through the browser.
  bool _trusted(HttpRequest request) {
    final hosts = {'localhost:$port', '127.0.0.1:$port'};
    if (!hosts.contains(request.headers.value('host'))) return false;
    final origin = request.headers.value('origin');
    if (request.method == 'GET') return true;
    // Neither type can be sent by another site without the browser asking first.
    final type = request.uri.path == '/api/export'
        ? 'video/mp4'
        : 'application/json';
    return origin != null &&
        hosts.any((h) => origin == 'http://$h') &&
        request.headers.contentType?.mimeType == type;
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      if (!_trusted(request)) return await _json(request, 403, 'Not allowed.');
      switch ((request.method, request.uri.path)) {
        case ('GET', '/api/providers'):
          await _json(request, 200, await listProviders());
        case ('POST', '/api/plan'):
          final body = PlanRequest.fromJson(await _body(request));
          await _json(
            request,
            200,
            await requestPlan(body, await loadSkill(body.style)),
          );
        case ('POST', '/api/check'):
          final body = await _body(request);
          final style = styleById(body['style']);
          if (style == null) throw AiException('Choose a skill first.');
          await _json(
            request,
            200,
            await checkClaims(style, '${body['text'] ?? ''}'),
          );
        case ('POST', '/api/export'):
          await _json(request, 200, {'saved': await _saveVideo(request)});
        case ('GET', _):
          await _file(request);
        default:
          await _json(request, 404, 'Not found.');
      }
    } on AiException catch (error) {
      await _json(request, 422, error.message);
    } on FormatException {
      await _json(request, 400, 'The request could not be read.');
    } on TypeError {
      await _json(request, 400, 'The request was incomplete.');
    } catch (error) {
      stderr.writeln(error);
      try {
        await _json(request, 500, 'Something went wrong on the local server.');
      } catch (_) {
        // The browser has already gone.
      }
    }
  }

  Future<Map<String, dynamic>> _body(HttpRequest request) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in request) {
      bytes.add(chunk);
      if (bytes.length > _maxBody) throw AiException('Too much data at once.');
    }
    final value = jsonDecode(utf8.decode(bytes.takeBytes()));
    if (value is! Map<String, dynamic>) throw const FormatException();
    return value;
  }

  Future<void> _json(HttpRequest request, int status, Object value) async {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(value is String ? {'error': value} : value));
    await request.response.close();
  }

  Future<void> _file(HttpRequest request) async {
    final parts = request.uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (parts.any((p) => p.startsWith('.') || p.contains('/'))) {
      return _json(request, 404, 'Not found.');
    }
    final path = parts.isEmpty ? 'index.html' : parts.join('/');
    final file = File('${webRoot.path}/$path');
    if (!await file.exists()) return _json(request, 404, 'Not found.');
    const types = {
      'html': 'text/html; charset=utf-8',
      'js': 'text/javascript; charset=utf-8',
      'mjs': 'text/javascript; charset=utf-8',
      'json': 'application/json',
      'wasm': 'application/wasm',
      'png': 'image/png',
      'otf': 'font/otf',
      'ttf': 'font/ttf',
    };
    request.response.headers
      ..set(
        'content-type',
        types[path.split('.').last] ?? 'application/octet-stream',
      )
      ..set('cache-control', 'no-cache');
    await request.response.addStream(file.openRead());
    await request.response.close();
  }

  /// Saves an exported video in its skill's folder and returns where, with the
  /// home folder as ~. Never replaces an earlier video.
  Future<String> _saveVideo(HttpRequest request) async {
    final query = request.uri.queryParameters;
    final style = styleById(query['style']);
    if (style == null) throw AiException('Choose a skill first.');
    final name = query['name'] ?? '';
    if (!RegExp(r'^[a-z0-9][a-z0-9-]{0,99}$').hasMatch(name)) {
      throw AiException('That file name cannot be used.');
    }
    final folder = Directory('${exportsRoot.path}/${style.id}');
    File? file;
    try {
      await folder.create(recursive: true);
      // Claiming the name first keeps two exports from sharing it.
      for (var n = 1; file == null; n++) {
        final next = File('${folder.path}/$name${n == 1 ? '' : '-$n'}.mp4');
        if (await next.exists()) continue;
        file = await next.create(exclusive: true);
      }
      final out = file.openWrite();
      var size = 0;
      try {
        await out.addStream(
          request.map((chunk) {
            size += chunk.length;
            if (size > _maxVideo) throw AiException('The video is too large.');
            return chunk;
          }),
        );
      } finally {
        await out.close();
      }
      if (size == 0) throw AiException('The video was empty.');
      final home = Platform.environment['HOME'];
      final path = file.absolute.path;
      return home != null && path.startsWith('$home/')
          ? path.replaceFirst(home, '~')
          : path;
    } catch (error) {
      // Leaves no half-written video behind.
      if (file != null && await file.exists()) await file.delete();
      if (error is FileSystemException) {
        throw AiException(
          'The video could not be saved: '
          '${error.osError?.message ?? error.message}.',
        );
      }
      rethrow;
    }
  }

  String _folder(VideoStyle style) => '${skillsRoot.path}/${style.skillFolder}';

  Future<String> loadSkill(VideoStyle style) async {
    const files = [
      'SKILL.md',
      'references/style-guide.md',
      'references/content-rules.md',
    ];
    try {
      return (await Future.wait([
        for (final f in files) File('${_folder(style)}/$f').readAsString(),
      ])).join('\n\n');
    } on FileSystemException {
      throw AiException(
        'The ${style.id} skill was not found in ${_folder(style)}.',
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
        '${_folder(style)}/scripts/check_claims.py',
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
