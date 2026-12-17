import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../support/api_harness.dart';
import '../../routes/notes/index.dart' as notes;

void main() {
  late ApiHarness api;
  setUp(() async {
    api = ApiHarness();
    for (final title in ['a', 'b', 'c']) {
      await api.seed(title);
    }
  });

  test('offset past the end is an empty page', () async {
    final response = await notes.onRequest(
      api.context(HttpMethod.get, '/notes?offset=10'),
    );
    expect(response.statusCode, HttpStatus.ok);
    final json = await jsonOf(response);
    expect([json['items'], json['total'], json['offset']], [isEmpty, 3, 10]);
  });

  test('last partial page unchanged', () async {
    final json = await jsonOf(
      await notes.onRequest(
        api.context(HttpMethod.get, '/notes?limit=2&offset=2'),
      ),
    );
    expect((json['items']! as List).length, 1);
  });
}
