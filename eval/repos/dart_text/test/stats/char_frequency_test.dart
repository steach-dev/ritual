import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('charFrequency ignores whitespace', () {
    expect(charFrequency('a b a'), {'a': 2, 'b': 1});
  });
}
