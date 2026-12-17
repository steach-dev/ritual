import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('list --category', () async {
    final harness = Harness(
      entries: [
        entry(1, '2026-01-05', -1250, 'food', note: 'Market'),
        entry(2, '2026-01-06', -90000, 'rent', note: 'Rent'),
      ],
    );
    await harness.run(['list', '--category', 'FOOD']);
    expect(harness.out.toString(), isNot(contains('Rent')));
  });
}
