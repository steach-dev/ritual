import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('camelCase and pascalCase', () {
    expect(camelCase('user_id value'), 'userIdValue');
    expect(pascalCase('user_id value'), 'UserIdValue');
  });

  test('capitalize leaves the rest of the word alone', () {
    expect(capitalize('dART'), 'DART');
    expect(capitalize(''), '');
  });
}
