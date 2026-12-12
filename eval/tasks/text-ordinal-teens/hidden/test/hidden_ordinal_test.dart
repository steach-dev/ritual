import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('teens take th', () {
    expect([11, 12, 13, 111, 112, 213].map(ordinal), [
      '11th', '12th', '13th', '111th', '112th', '213th', //
    ]);
  });

  test('other suffixes are unchanged', () {
    expect([1, 2, 3, 4, 21, 22, 23, 101, 0].map(ordinal), [
      '1st', '2nd', '3rd', '4th', '21st', '22nd', '23rd', '101st', '0th', //
    ]);
  });
}
