import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('A1: capitalises each word and lowercases the rest', () {
    expect(titleCase('hELLO wORLD'), 'Hello World');
  });

  test('A2: keeps spacing and punctuation, empty stays empty', () {
    expect(titleCase('  hi,  there! '), '  Hi,  There! ');
    expect(titleCase(''), '');
  });
}
