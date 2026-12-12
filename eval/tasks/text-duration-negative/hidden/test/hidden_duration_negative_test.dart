import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('negative durations get a minus', () {
    expect(formatDuration(const Duration(seconds: -5)), '-5s');
    expect(formatDuration(const Duration(minutes: -3, seconds: -5)), '-3m 05s');
    expect(formatDuration(const Duration(hours: -2, minutes: -7)), '-2h 07m');
  });

  test('zero and positive unchanged', () {
    expect(formatDuration(Duration.zero), '0s');
    expect(formatDuration(const Duration(minutes: 3, seconds: 5)), '3m 05s');
  });
}
