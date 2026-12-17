import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../../support/api_harness.dart';
import '../../../routes/notes/[id].dart' as note;

void main() {
  test('304 for the current ETag', () async {
    final api = ApiHarness();
    await api.seed('a');
    final first = await note.onRequest(
      api.context(HttpMethod.get, '/notes/n1'),
      'n1',
    );
    final again = await note.onRequest(
      api.context(
        HttpMethod.get,
        '/notes/n1',
        headers: {
          HttpHeaders.ifNoneMatchHeader: first.headers[HttpHeaders.etagHeader]!,
        },
      ),
      'n1',
    );
    expect(again.statusCode, HttpStatus.notModified);
  });
}
