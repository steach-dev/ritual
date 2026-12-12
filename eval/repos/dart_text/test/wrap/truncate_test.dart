import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('truncate keeps short text and ends cut text with an ellipsis', () {
    expect(truncate('short', 10), 'short');
    expect(truncate('Hello world', 6), 'Hello…');
  });

  test('truncateWords cuts at a word boundary', () {
    expect(truncateWords('The quick brown fox', 12), 'The quick…');
  });

  test('truncate rejects a zero length', () {
    expect(() => truncate('x', 0), throwsRangeError);
  });
}
