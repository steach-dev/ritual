import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('A1: first letters of each word, hyphenated parts included', () {
    expect(initials('ada lovelace'), 'AL');
    expect(initials('Mary-Jane Smith'), 'MJS');
  });

  test('A2: at most max letters, empty for no letters', () {
    expect(initials('a b c d'), 'ABC');
    expect(initials('!!'), '');
  });
}
