import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('negative', () {
    expect(formatDuration(const Duration(seconds: -5)), '-5s');
  });
}
