import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('readingMinutes rounds up and is at least one', () {
    expect(readingMinutes('word'), 1);
    expect(readingMinutes(List.filled(401, 'w').join(' ')), 3);
  });
}
