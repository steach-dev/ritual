import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('snakeCase and constantCase', () {
    expect(snakeCase('userIdValue'), 'user_id_value');
    expect(constantCase('userIdValue'), 'USER_ID_VALUE');
  });
}
