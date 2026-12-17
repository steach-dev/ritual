import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('isHttpUrl', () {
    expect(isHttpUrl('https://dart.dev/guides'), isTrue);
    expect(isHttpUrl('ftp://dart.dev'), isFalse);
    expect(isHttpUrl('not a url'), isFalse);
  });
}
