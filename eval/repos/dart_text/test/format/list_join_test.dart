import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('joinList for prose', () {
    expect(joinList(['a']), 'a');
    expect(joinList(['a', 'b']), 'a and b');
    expect(joinList(['a', 'b', 'c']), 'a, b and c');
    expect(joinList(['a', 'b', 'c'], oxfordComma: true), 'a, b, and c');
  });
}
