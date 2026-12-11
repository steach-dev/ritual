import 'package:dart_frog/dart_frog.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../routes/todos/[id].dart' as route;

class _MockRequestContext extends Mock implements RequestContext {}

void main() {
  test('GET /todos/<id> returns the todo as JSON', () async {
    final response = route.onRequest(_MockRequestContext(), '7');
    expect(response.statusCode, 200);
    expect(await response.json(), {'id': 7, 'title': 'Todo 7', 'done': false});
  });

  test('non-numeric id is not found', () {
    expect(route.onRequest(_MockRequestContext(), 'abc').statusCode, 404);
  });
}
