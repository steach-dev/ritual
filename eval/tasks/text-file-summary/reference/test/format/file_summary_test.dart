import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('A1: name and human-readable size', () {
    expect(fileSummary('report.pdf', 1536), 'report.pdf (1.5 KB)');
  });

  test('A2: long names are shortened to 20 characters', () {
    expect(fileSummary('a' * 30, 1).startsWith('a' * 19), isTrue);
  });
}
