import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('sentences splits at terminal punctuation before a capital', () {
    expect(sentences('Hi there. How are you? Fine!'), [
      'Hi there.',
      'How are you?',
      'Fine!',
    ]);
  });

  test('sentences of blank text is empty', () {
    expect(sentences('   '), isEmpty);
  });
}
