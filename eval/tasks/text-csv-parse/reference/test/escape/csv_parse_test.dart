import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('round trip', () {
    expect(parseCsvRow(csvRow(['a, b', 'c'])), ['a, b', 'c']);
  });
}
