import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('A1: teens take th', () {
    expect([11, 12, 13, 111].map(ordinal), ['11th', '12th', '13th', '111th']);
  });

  test('A2: other suffixes are unchanged', () {
    expect([1, 2, 3, 4, 21, 102].map(ordinal), [
      '1st', '2nd', '3rd', '4th', '21st', '102nd', //
    ]);
  });
}
