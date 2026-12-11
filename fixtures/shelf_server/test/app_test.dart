import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_server/app.dart';
import 'package:test/test.dart';

Future<Response> _get(String path) => Future.value(
  buildHandler()(Request('GET', Uri.parse('http://localhost$path'))),
);

void main() {
  test('GET /todos/<id> returns the todo as JSON', () async {
    final res = await _get('/todos/7');
    expect(res.statusCode, 200);
    expect(jsonDecode(await res.readAsString()), {
      'id': 7,
      'title': 'Todo 7',
      'done': false,
    });
  });

  test('non-numeric id is not routed', () async {
    expect((await _get('/todos/abc')).statusCode, 404);
  });
}
