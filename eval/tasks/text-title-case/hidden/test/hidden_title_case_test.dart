import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('capitalises each word and lowercases the rest', () {
    expect(titleCase('hELLO dART wORLD'), 'Hello Dart World');
  });

  test('keeps spacing and punctuation', () {
    expect(titleCase('  hi,  there! '), '  Hi,  There! ');
  });

  test('handles empty and digit-led words', () {
    expect(titleCase(''), '');
    expect(titleCase('3d printing'), '3d Printing');
  });
}
