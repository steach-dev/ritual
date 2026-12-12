import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../../support/api_harness.dart';
import '../../../routes/notes/index.dart' as notes;

void main() {
  test('q filters', () async {
    final api = ApiHarness();
    await api.seed('Milk');
    await api.seed('Bread');
    final response = await notes.onRequest(
      api.context(HttpMethod.get, '/notes?q=MILK'),
    );
    expect(response.statusCode, HttpStatus.ok);
    expect((await jsonOf(response))['total'], 1);
  });
}
