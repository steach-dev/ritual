import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('sums', () async {
    final harness = Harness(entries: [entry(1, '2026-01-05', -150, 'food')]);
    await harness.run(['total']);
    expect(harness.lines.single, 'Total: -€1.50');
  });
}
