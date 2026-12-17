import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../support/api_harness.dart';
import '../../routes/notes/index.dart' as notes;

void main() {
  late ApiHarness api;
  setUp(() async {
    api = ApiHarness();
    await api.seed('Shopping', body: 'Milk and eggs', tags: ['home']);
    await api.seed('MILK run', tags: ['errand']);
    await api.seed('Standup', body: 'Sprint review', tags: ['work']);
  });

  Future<Map<String, Object?>> list(String query) async => jsonOf(
    await notes.onRequest(api.context(HttpMethod.get, '/notes?$query')),
  );

  List<Object?> titles(Map<String, Object?> json) => [
    for (final item in json['items']! as List) (item as Map)['title'],
  ];

  test('title or body, any case', () async {
    expect(
      titles(await list('q=milk')),
      unorderedEquals(['Shopping', 'MILK run']),
    );
  });

  test('combines with tag', () async {
    expect(titles(await list('q=milk&tag=errand')), ['MILK run']);
  });

  test('total counts matches across pages', () async {
    final json = await list('q=milk&limit=1');
    expect([json['total'], (json['items']! as List).length], [2, 1]);
  });

  test('empty q matches everything', () async {
    expect((await list('q='))['total'], 3);
  });
}
