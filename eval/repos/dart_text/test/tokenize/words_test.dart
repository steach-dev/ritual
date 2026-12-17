import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('words keeps inner apostrophes and drops punctuation', () {
    expect(words("Don't panic, it's 42!"), ["Don't", 'panic', "it's", '42']);
  });

  test('identifierWords splits camel, snake and acronyms', () {
    expect(identifierWords('userIDValue'), ['user', 'id', 'value']);
    expect(identifierWords('user_id-value'), ['user', 'id', 'value']);
  });
}
