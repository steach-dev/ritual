import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('pluralize', () {
    expect(pluralize(1, 'file'), '1 file');
    expect(pluralize(3, 'file'), '3 files');
    expect(pluralize(2, 'child', plural: 'children'), '2 children');
  });
}
