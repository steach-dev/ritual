import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../../support/api_harness.dart';

import '../../../routes/notes/[id].dart' as route;

void main() {
  late ApiHarness api;
  setUp(() => api = ApiHarness());

  test('GET returns the note', () async {
    final note = await api.seed('Hello');
    final json = await jsonOf(
      await route.onRequest(
        api.context(HttpMethod.get, '/notes/${note.id}'),
        note.id,
      ),
    );
    expect(json['title'], 'Hello');
  });

  test('GET of a missing note is a 404 problem', () async {
    final response = await route.onRequest(
      api.context(HttpMethod.get, '/notes/n9'),
      'n9',
    );
    expect(response.statusCode, HttpStatus.notFound);
    expect((await jsonOf(response))['title'], 'Note n9 not found');
  });

  test('PUT replaces every field', () async {
    final note = await api.seed('Hello', body: 'old', tags: ['a']);
    api.now = api.now.add(const Duration(days: 1));
    final response = await route.onRequest(
      api.context(HttpMethod.put, '/notes/${note.id}', body: {'title': 'Bye'}),
      note.id,
    );
    final json = await jsonOf(response);
    expect([json['title'], json['body'], json['tags']], ['Bye', '', isEmpty]);
    expect(json['updatedAt'], '2026-03-02T12:00:00.000Z');
  });

  test('PUT validates', () async {
    final note = await api.seed('Hello');
    final response = await route.onRequest(
      api.context(HttpMethod.put, '/notes/${note.id}', body: {'tags': 'x'}),
      note.id,
    );
    expect(response.statusCode, HttpStatus.badRequest);
  });

  test('DELETE', () async {
    final note = await api.seed('Hello');
    final response = await route.onRequest(
      api.context(HttpMethod.delete, '/notes/${note.id}'),
      note.id,
    );
    expect(response.statusCode, HttpStatus.noContent);
    expect(await api.notes.find(note.id), isNull);
  });
}
