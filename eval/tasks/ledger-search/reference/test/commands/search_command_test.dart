import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('finds notes', () async {
    final harness = Harness(
      entries: [entry(1, '2026-01-05', -450, 'cafe', note: 'Flat white')],
    );
    await harness.run(['search', 'white']);
    expect(harness.out.toString(), contains('Flat white'));
  });
}
