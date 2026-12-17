import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('formatBytes picks binary units with one decimal', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(3 * 1024 * 1024), '3.0 MB');
  });
}
