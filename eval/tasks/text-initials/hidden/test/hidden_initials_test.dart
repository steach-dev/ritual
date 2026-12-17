import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('first letters, uppercased', () {
    expect(initials('ada lovelace'), 'AL');
    expect(initials('Mary-Jane Smith'), 'MJS');
  });

  test('apostrophes stay inside a word', () {
    expect(initials("conan o'brien"), 'CO');
  });

  test('limits and empty names', () {
    expect(initials('a b c d e'), 'ABC');
    expect(initials('a b c d e', max: 5), 'ABCDE');
    expect(initials('  !! '), '');
  });
}
