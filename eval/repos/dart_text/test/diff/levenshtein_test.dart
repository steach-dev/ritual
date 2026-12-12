import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('levenshtein', () {
    expect(levenshtein('kitten', 'sitting'), 3);
    expect(levenshtein('', 'abc'), 3);
  });
}
