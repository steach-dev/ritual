import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('similarity is 1 for equal strings', () {
    expect(similarity('dart', 'dart'), 1);
  });

  test('closest picks the nearest candidate', () {
    expect(closest('fluter', ['dart', 'flutter', 'kotlin']), 'flutter');
    expect(closest('zzz', ['dart']), isNull);
  });
}
