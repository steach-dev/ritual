import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('counts per category', () async {
    final harness = Harness(
      entries: [
        entry(1, '2026-01-05', -100, 'food'),
        entry(2, '2026-01-06', -100, 'food'),
        entry(3, '2026-01-07', 100, 'gift'),
      ],
    );
    await harness.run(['categories']);
    expect(harness.lines.skip(2), ['food            2', 'gift            1']);
  });
}
