import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('ordinal suffixes', () {
    expect([1, 2, 3, 4, 21, 102].map(ordinal), [
      '1st',
      '2nd',
      '3rd',
      '4th',
      '21st',
      '102nd',
    ]);
  });
}
