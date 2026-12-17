import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../../support/api_harness.dart';

import '../../../routes/notes/[id]/archive.dart' as route;

void main() {
  late ApiHarness api;
  setUp(() => api = ApiHarness());

  test('POST archives', () async {
    final note = await api.seed('Hello');
    final json = await jsonOf(
      await route.onRequest(
        api.context(HttpMethod.post, '/notes/${note.id}/archive'),
        note.id,
      ),
    );
    expect(json['archived'], true);
    expect((await api.notes.find(note.id))!.archived, isTrue);
  });

  test('missing note', () async {
    final response = await route.onRequest(
      api.context(HttpMethod.post, '/notes/n9/archive'),
      'n9',
    );
    expect(response.statusCode, HttpStatus.notFound);
  });

  test('GET is 405', () async {
    final note = await api.seed('Hello');
    final response = await route.onRequest(
      api.context(HttpMethod.get, '/notes/${note.id}/archive'),
      note.id,
    );
    expect(response.statusCode, HttpStatus.methodNotAllowed);
  });
}
