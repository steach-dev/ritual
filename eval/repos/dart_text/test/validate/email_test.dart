import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('isEmail', () {
    expect(isEmail('ada@example.com'), isTrue);
    expect(isEmail('ada@example'), isFalse);
    expect(isEmail('a da@example.com'), isFalse);
  });
}
