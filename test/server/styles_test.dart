import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiktokeditor/config/video_styles.dart';
import 'package:tiktokeditor/server/ai.dart';
import 'package:tiktokeditor/server/style_store.dart';
import 'package:tiktokeditor/server/suggest.dart';

/// 20261225 - A new style the way the AI returns it.
Map<String, dynamic> draft({String id = 'Desk Setup!'}) => {
  'id': id,
  'summary': 'Quiet desk videos',
  'planning': 'Hold each shot for 5 seconds.',
  'titleRule': 'product is the desk theme.',
  'detailHint': 'Theme',
  'titleTop': 0.2,
  'brandSize': 50,
  'productSize': 9000,
  'detailSize': 40,
  'captionSize': 90,
  'captionHeight': -3,
  'captionWidth': 0.7,
  'guide': 'Slow and calm.',
};

void main() {
  late Directory root;
  late StyleStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('styles_test');
    await Process.run('cp', [
      '-R',
      'skills/product-video-style',
      'skills/swelas77-video-style',
      root.path,
    ]);
    store = StyleStore(root);
  });
  tearDown(() => root.delete(recursive: true));

  test('a drafted style gets a safe name and sizes that fit the picture', () {
    final style = VideoStyle.fromJson(draft());
    expect(style.id, 'desk-setup');
    expect(style.titleSizes.$2, 160);
    expect(style.captionHeight, 0.2);
    expect(style.colorLabels, isFalse);
    expect(VideoStyle.fromJson(style.toJson()).toJson(), style.toJson());
    for (final bad in ['', '../..', 'new']) {
      expect(() => VideoStyle.fromJson(draft(id: bad)), throwsFormatException);
    }
    expect(
      () => VideoStyle.fromJson(draft()..remove('planning')),
      throwsFormatException,
    );
  });

  test('a saved style is found again and keeps the shared rules', () async {
    final saved = await store.save(draft());
    final again = await StyleStore(root).byId('desk-setup');
    expect(again?.toJson(), saved.toJson());
    expect((await store.all()).length, videoStyles.length + 1);

    final skill = await store.skillText(again!);
    expect(skill, contains('Slow and calm.'));
    expect(skill, contains('# Content rules for overlays'));
    expect(File('${root.path}/desk-setup-style/scripts').existsSync(), isFalse);
    final hits = await store.checkClaims(again, 'yayaman ka dito');
    expect(hits.single['level'], 'BLOCK');
  });

  test('never replaces a style and refuses a taken name', () async {
    await store.save(draft());
    await expectLater(
      store.save(draft()..['guide'] = 'other'),
      throwsA(isA<AiException>()),
    );
    await expectLater(
      store.save(draft(id: 'swelas')),
      throwsA(isA<AiException>()),
    );
    expect(
      await store.skillText((await store.byId('desk-setup'))!),
      contains('Slow and calm.'),
    );
  });

  test('a damaged style file does not hide the others', () async {
    await store.save(draft());
    final bad = Directory('${root.path}/bad-style')..createSync();
    File('${bad.path}/style.json').writeAsStringSync('{');
    // A folder must match the name inside it.
    final moved = Directory('${root.path}/moved-style')..createSync();
    File('${moved.path}/style.json').writeAsStringSync(
      jsonEncode(VideoStyle.fromJson(draft(id: 'elsewhere')).toJson()),
    );
    expect(
      [for (final s in await store.all()) s.id],
      [for (final s in videoStyles) s.id, 'desk-setup'],
    );
  });

  Map<String, dynamic> request({int examples = 0, bool learn = false}) => {
    'provider': 'claude',
    'request': 'Family gift video',
    'script': 'Something yellow',
    'learn': learn,
    'clips': [
      {'name': 'a.mp4', 'duration': 4, 'sheet': 'AAAA'},
    ],
    'examples': [
      for (var i = 0; i < examples; i++)
        {'name': 'like$i.mp4', 'duration': 9, 'sheet': 'AAAA'},
    ],
  };

  test('the AI is asked to choose from every style', () {
    final asked = SuggestRequest.fromJson(request(), videoStyles);
    for (final s in videoStyles) {
      expect(asked.prompt, contains('${s.id}: ${s.summary}'));
    }
    expect(asked.prompt, contains('Family gift video'));
    expect(asked.prompt, contains('Something yellow'));
    expect(asked.images, hasLength(1));
    // Nothing to learn from, so a new style is not an option.
    expect(jsonEncode(asked.schema), isNot(contains('"new"')));
  });

  test('a new style is offered only with examples', () {
    final asked = SuggestRequest.fromJson(request(examples: 2), videoStyles);
    expect(asked.images, hasLength(3));
    expect(asked.prompt, contains('like1.mp4'));
    expect(jsonEncode(asked.schema), contains('"new"'));
    expect(jsonEncode(asked.schema), contains('swelas'));

    final learn = SuggestRequest.fromJson(
      request(examples: 1, learn: true),
      videoStyles,
    );
    expect(jsonEncode(learn.schema), isNot(contains('swelas')));
    expect(
      () => SuggestRequest.fromJson(request(learn: true), videoStyles),
      throwsA(isA<AiException>()),
    );
    expect(
      () => SuggestRequest.fromJson(request(examples: 6), videoStyles),
      throwsA(isA<AiException>()),
    );
  });

  test('needs something to go on', () {
    expect(
      () => SuggestRequest.fromJson({
        'provider': 'claude',
        'clips': [],
        'request': ' ',
      }, videoStyles),
      throwsA(isA<AiException>()),
    );
  });

  test('reads a suggestion and rejects styles that do not exist', () {
    final plain = SuggestRequest.fromJson(request(), videoStyles);
    expect(plain.read({'style': 'swelas', 'reason': 'Soap demo.'}), {
      'style': 'swelas',
      'reason': 'Soap demo.',
      'draft': null,
    });
    for (final style in ['new', 'other', null]) {
      expect(
        () => plain.read({'style': style, 'reason': '', 'draft': draft()}),
        throwsA(isA<AiException>()),
      );
    }
    final learned = SuggestRequest.fromJson(
      request(examples: 1),
      videoStyles,
    ).read({'style': 'new', 'reason': 'Slow.', 'draft': draft()});
    expect((learned['draft'] as Map)['id'], 'desk-setup');
    expect((learned['draft'] as Map)['guide'], 'Slow and calm.');
  });
}
