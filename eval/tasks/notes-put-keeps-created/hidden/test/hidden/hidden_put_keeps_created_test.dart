import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../support/api_harness.dart';
import '../../routes/notes/[id].dart' as note;

void main() {
  late ApiHarness api;
  late Response response;
  setUp(() async {
    api = ApiHarness();
    await api.seed('Hello');
    api.now = DateTime.utc(2026, 3, 9, 8);
    response = await note.onRequest(
      api.context(HttpMethod.put, '/notes/n1', body: {'title': 'Bye'}),
      'n1',
    );
  });

  test('response keeps createdAt', () async {
    expect(response.statusCode, HttpStatus.ok);
    final json = await jsonOf(response);
    expect(json['createdAt'], '2026-03-01T12:00:00.000Z');
    expect(json['updatedAt'], '2026-03-09T08:00:00.000Z');
  });

  test('storage keeps createdAt', () async {
    expect(
      (await api.notes.find('n1'))!.createdAt,
      DateTime.utc(2026, 3, 1, 12),
    );
  });
}
