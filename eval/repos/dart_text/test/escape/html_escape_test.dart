import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('escapeHtml', () {
    expect(
      escapeHtml('<a href="x">Tom & Jerry</a>'),
      '&lt;a href=&quot;x&quot;&gt;Tom &amp; Jerry&lt;/a&gt;',
    );
  });
}
