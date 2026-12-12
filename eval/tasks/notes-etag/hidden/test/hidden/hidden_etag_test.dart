import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../support/api_harness.dart';
import '../../routes/notes/[id].dart' as note;

void main() {
  late ApiHarness api;
  late String etag;
  setUp(() async {
    api = ApiHarness();
    await api.seed('Hello');
    final first = await note.onRequest(
      api.context(HttpMethod.get, '/notes/n1'),
      'n1',
    );
    etag = first.headers[HttpHeaders.etagHeader]!;
  });

  Future<Response> getWith(String tag) => note.onRequest(
    api.context(
      HttpMethod.get,
      '/notes/n1',
      headers: {HttpHeaders.ifNoneMatchHeader: tag},
    ),
    'n1',
  );

  test('matching If-None-Match is 304 with no body', () async {
    final response = await getWith(etag);
    expect(response.statusCode, HttpStatus.notModified);
    expect(await response.body(), isEmpty);
  });

  test('another tag is a 200', () async {
    expect((await getWith('"other"')).statusCode, HttpStatus.ok);
  });

  test('a changed note has a new ETag', () async {
    api.now = api.now.add(const Duration(minutes: 5));
    await note.onRequest(
      api.context(HttpMethod.put, '/notes/n1', body: {'title': 'Bye'}),
      'n1',
    );
    final response = await getWith(etag);
    expect(response.statusCode, HttpStatus.ok);
    expect(response.headers[HttpHeaders.etagHeader], isNot(etag));
    expect((await jsonOf(response))['title'], 'Bye');
  });
}
