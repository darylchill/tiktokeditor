import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiktokeditor/server/ai.dart';
import 'package:tiktokeditor/server/server.dart';
import 'package:tiktokeditor/config/video_styles.dart';
import 'package:tiktokeditor/config/version.dart';

void main() {
  late EditorServer server;
  late Directory web;
  late Directory exports;

  setUp(() async {
    HttpOverrides.global = null;
    web = await Directory.systemTemp.createTemp('editor_test');
    await File('${web.path}/index.html').writeAsString('home');
    exports = Directory(
      '${web.path}/../${web.uri.pathSegments.reversed.skip(1).first}_out',
    );
    server = EditorServer(
      exportsRoot: exports,
      webRoot: web,
      skillsRoot: Directory('skills'),
    );
    await server.start(0);
  });
  tearDown(() async {
    await server.stop();
    await web.delete(recursive: true);
    if (exports.existsSync()) await exports.delete(recursive: true);
  });

  Future<(int, String)> send(
    String method,
    String path, {
    Object? body,
    String? origin,
    String? host,
  }) async {
    final client = HttpClient();
    final request = await client.open(method, '127.0.0.1', server.port, path);
    if (host != null) request.headers.set('host', host);
    if (origin != null) request.headers.set('origin', origin);
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    client.close();
    return (response.statusCode, text);
  }

  String own() => 'http://localhost:${server.port}';

  test('serves the app but nothing outside it', () async {
    expect(await send('GET', '/'), (200, 'home'));
    expect((await send('GET', '/%2e%2e/pubspec.yaml')).$1, 404);
    expect((await send('GET', '/..%2fpubspec.yaml')).$1, 404);
  });

  test('refuses other websites and rebound hosts', () async {
    const body = {'style': 'swelas', 'text': 'hi'};
    expect((await send('POST', '/api/check', body: body)).$1, 403);
    expect(
      (await send(
        'POST',
        '/api/check',
        body: body,
        origin: 'http://evil.test',
      )).$1,
      403,
    );
    expect((await send('GET', '/', host: 'evil.test')).$1, 403);
  });

  test('uses the skill checker', () async {
    final (status, text) = await send(
      'POST',
      '/api/check',
      body: {'style': 'swelas', 'text': 'Nakakatulong sa arthritis 💕'},
      origin: own(),
    );
    expect(status, 200);
    final levels = [for (final hit in jsonDecode(text) as List) hit['level']];
    expect(levels, containsAll(['BLOCK', 'REVIEW']));
  });

  test('saves each export in its skill folder, never replacing one', () async {
    Future<(int, String)> save(
      String query, {
      String? from,
      List<int> bytes = const [1, 2, 3],
    }) async {
      final client = HttpClient();
      final request = await client.postUrl(
        Uri.parse('http://127.0.0.1:${server.port}/api/export?$query'),
      );
      request.headers
        ..contentType = ContentType('video', 'mp4')
        ..set('origin', from ?? own());
      request.add(bytes);
      final response = await request.close();
      final text = await utf8.decodeStream(response);
      client.close();
      return (response.statusCode, text);
    }

    String saved(String path) =>
        jsonEncode({'saved': '${exports.absolute.path}/$path'});
    expect(await save('style=swelas&name=soap'), (
      200,
      saved('swelas/soap.mp4'),
    ));
    expect(await save('style=lucky7bodega&name=soap'), (
      200,
      saved('lucky7bodega/soap.mp4'),
    ));
    expect(await save('style=swelas&name=soap', bytes: [9]), (
      200,
      saved('swelas/soap-2.mp4'),
    ));
    expect(File('${exports.path}/swelas/soap.mp4').readAsBytesSync(), [
      1,
      2,
      3,
    ]);

    expect((await save('style=other&name=soap')).$1, 422);
    expect((await save('style=swelas&name=..%2Fsoap')).$1, 422);
    expect((await save('style=swelas&name=none', bytes: [])).$1, 422);
    expect(
      (await save('style=swelas&name=x', from: 'http://evil.test')).$1,
      403,
    );
    expect([
      for (final f in exports.listSync(recursive: true).whereType<File>()) f,
    ], hasLength(3));
  });

  test('explains missing input', () async {
    final (status, text) = await send(
      'POST',
      '/api/plan',
      body: {
        'style': 'swelas',
        'provider': 'claude',
        'clips': [],
        'script': 'x',
      },
      origin: own(),
    );
    expect(status, 422);
    expect(text, contains('clips'));
  });

  test('prompt carries the skill, script and voice length', () async {
    PlanRequest request(VideoStyle style) => PlanRequest(
      style: style,
      provider: 'claude',
      model: '',
      apiKey: '',
      script: 'MY SCRIPT',
      clips: [ClipInfo('a\nb.mp4', 4, '')],
      voiceSeconds: 12,
    );
    final [swelas, lucky, product, color] = videoStyles;
    final prompt = buildPrompt(
      request(swelas),
      await server.styles.skillText(swelas),
    );
    expect(prompt, contains('MY SCRIPT'));
    expect(prompt, contains('12.0 seconds'));
    expect(prompt, contains('a b.mp4'));
    expect(prompt, contains('# Swelas 77 video style'));
    expect(prompt, contains('2 to 4 seconds each'));
    expect(prompt, isNot(contains('LUCKY 7 BODEGA')));

    final other = buildPrompt(
      request(lucky),
      await server.styles.skillText(lucky),
    );
    expect(other, contains('# LUCKY 7 BODEGA video style'));
    expect(other, contains('one continuous take'));
    expect(other, isNot(contains('2 to 4 seconds each')));

    final merged = buildPrompt(
      request(product),
      await server.styles.skillText(product),
    );
    expect(merged, contains('# Product video style'));
    expect(merged, contains('Let the script and the footage set the pace'));
    expect(merged, contains('only the words spoken'));

    final rounds = buildPrompt(
      request(color),
      await server.styles.skillText(color),
    );
    expect(rounds, contains('# Color exchange gift style'));
    expect(rounds, contains('one label per color round'));
    expect(rounds, isNot(contains('only the words spoken')));
  });

  test('color rounds are not cut to reading speed when there is no voice', () {
    String prompt(String id) => buildPrompt(
      PlanRequest(
        style: styleById(id)!,
        provider: 'claude',
        model: '',
        apiKey: '',
        script: 'Something yellow',
        clips: [ClipInfo('a.mp4', 40, '')],
        voiceSeconds: null,
      ),
      '',
    );
    expect(prompt('swelas'), contains('1 second for every 2 spoken words'));
    expect(
      prompt('color-exchange'),
      isNot(contains('1 second for every 2 spoken words')),
    );
  });

  test('checks text with the chosen skill and refuses unknown ones', () async {
    Future<(int, String)> check(String style) => send(
      'POST',
      '/api/check',
      body: {'style': style, 'text': 'yayaman ka dito'},
      origin: own(),
    );
    expect(await check('swelas'), (200, '[]'));
    expect((await check('lucky7bodega')).$2, contains('BLOCK'));
    expect((await check('product-video')).$2, contains('BLOCK'));
    expect((await check('../swelas77-video-style')).$1, 422);
  });

  test('the version on screen matches the project', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: $appVersion+'),
    );
  });

  test('reads fenced replies and rejects unusable ones', () {
    expect(parsePlan('```json\n{"shots":[]}\n```')['shots'], isEmpty);
    expect(() => parsePlan('sorry'), throwsA(isA<AiException>()));
    expect(() => parsePlan('{"a":1}'), throwsA(isA<AiException>()));
  });
}
