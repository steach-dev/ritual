import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('quoted fields', () {
    expect(parseCsvRow('a,"b, c","say ""hi"""'), ['a', 'b, c', 'say "hi"']);
  });

  test('round-trips csvRow', () {
    const fields = [
      'plain',
      '',
      'comma, here',
      'line\nbreak',
      '"quoted"',
      ' spaced ',
    ];
    expect(parseCsvRow(csvRow(fields)), fields);
  });

  test('empty row and empty fields', () {
    expect(parseCsvRow(''), ['']);
    expect(parseCsvRow(',,'), ['', '', '']);
  });

  test('unclosed quote', () {
    expect(() => parseCsvRow('a,"b'), throwsFormatException);
  });
}
