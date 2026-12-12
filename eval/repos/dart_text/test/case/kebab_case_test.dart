import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('kebabCase', () {
    expect(kebabCase('HTTPServerError'), 'http-server-error');
  });
}
