import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../../support/api_harness.dart';
import '../../../routes/notes/[id].dart' as note;

void main() {
  test('patch title', () async {
    final api = ApiHarness();
    await api.seed('a', body: 'keep');
    final response = await note.onRequest(
      api.context(HttpMethod.patch, '/notes/n1', body: {'title': 'b'}),
      'n1',
    );
    expect(response.statusCode, HttpStatus.ok);
    expect((await api.notes.find('n1'))!.body, 'keep');
  });
}
