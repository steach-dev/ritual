import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('wordWrap breaks between words', () {
    expect(wordWrap('the quick brown fox jumps', 10), [
      'the quick',
      'brown fox',
      'jumps',
    ]);
  });

  test('a word longer than the width gets its own line', () {
    expect(wordWrap('a extraordinarily b', 5), ['a', 'extraordinarily', 'b']);
  });
}
