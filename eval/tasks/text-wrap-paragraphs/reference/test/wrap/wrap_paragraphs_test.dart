import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('paragraphs', () {
    expect(wordWrap('a\n\nb', 5), ['a', '', 'b']);
  });
}
