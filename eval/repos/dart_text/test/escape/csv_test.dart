import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('csvRow quotes fields that need it', () {
    expect(csvRow(['a', 'b,c', 'say "hi"']), 'a,"b,c","say ""hi"""');
  });
}
