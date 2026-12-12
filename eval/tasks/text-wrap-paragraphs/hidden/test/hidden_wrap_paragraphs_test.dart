import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('paragraphs wrap separately with one empty line between', () {
    expect(wordWrap('aaa bbb\n\nccc ddd', 3), ['aaa', 'bbb', '', 'ccc', 'ddd']);
  });

  test('several blank lines, also with spaces, make one empty line', () {
    expect(wordWrap('one\n\n  \n\ntwo', 10), ['one', '', 'two']);
  });

  test('a single line break is whitespace', () {
    expect(wordWrap('aaa\nbbb', 7), ['aaa bbb']);
  });

  test('no empty lines at the ends', () {
    expect(wordWrap('\n\nhello world\n\n', 5), ['hello', 'world']);
  });
}
