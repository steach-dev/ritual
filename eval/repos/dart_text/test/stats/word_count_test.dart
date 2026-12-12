import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('wordCount', () {
    expect(wordCount('one two  three'), 3);
  });

  test('wordFrequency orders by count', () {
    expect(wordFrequency('b a b').first, isA<MapEntry<String, int>>());
    expect(wordFrequency('b a b').first.key, 'b');
  });
}
