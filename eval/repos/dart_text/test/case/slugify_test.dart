import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('slugify lowercases and hyphenates words', () {
    expect(slugify('Hello, Dart World!'), 'hello-dart-world');
  });

  test('slugify takes a separator and drops apostrophes', () {
    expect(slugify("Don't Stop", separator: '_'), 'dont_stop');
  });
}
