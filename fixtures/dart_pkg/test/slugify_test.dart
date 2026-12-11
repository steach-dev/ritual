import 'package:dart_pkg/dart_pkg.dart';
import 'package:test/test.dart';

void main() {
  test('slugify joins alphanumeric runs with hyphens', () {
    expect(slugify('  Hello, Dart World! 3 '), 'hello-dart-world-3');
    expect(slugify('!!!'), '');
  });
}
