import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('isHexColor', () {
    expect(['#abc', '#AABBCC', '#aabbccdd'].every(isHexColor), isTrue);
    expect(isHexColor('#abcd'), isFalse);
  });
}
