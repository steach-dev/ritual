import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../support/api_harness.dart';
import '../../routes/notes/[id].dart' as note;

void main() {
  late ApiHarness api;
  setUp(() async {
    api = ApiHarness();
    await api.seed('Trip', body: 'Pack bags', tags: ['travel']);
    api.now = DateTime.utc(2026, 3, 4);
  });

  Future<Response> patch(Object body, [String id = 'n1']) => note.onRequest(
    api.context(HttpMethod.patch, '/notes/$id', body: body),
    id,
  );

  test('only present fields change', () async {
    final json = await jsonOf(await patch({'title': 'Trip to Rome'}));
    expect(
      [json['title'], json['body'], json['tags']],
      [
        'Trip to Rome',
        'Pack bags',
        ['travel'],
      ],
    );
    expect(json['updatedAt'], '2026-03-04T00:00:00.000Z');
  });

  test('tags are normalised and stored', () async {
    await patch({
      'tags': ['Rome', 'rome', 'summer'],
    });
    expect((await api.notes.find('n1'))!.tags, ['rome', 'summer']);
  });

  test('present fields are validated', () async {
    final response = await patch({'title': ''});
    expect(response.statusCode, HttpStatus.badRequest);
    expect(((await jsonOf(response))['errors']! as Map).keys, ['title']);
  });

  test('missing note', () async {
    expect((await patch({'title': 'x'}, 'n9')).statusCode, HttpStatus.notFound);
  });
}
