import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  late Harness harness;
  setUp(
    () => harness = Harness(
      entries: [
        entry(1, '2026-01-05', -1250, 'food', note: 'Market'),
        entry(2, '2026-01-07', -900, 'food', note: 'Bakery', tags: {'treat'}),
        entry(3, '2026-01-06', -90000, 'rent', note: 'January rent'),
      ],
    ),
  );

  test('list keeps one category, any case', () async {
    await harness.run(['list', '--category', 'Food']);
    expect(harness.out.toString(), contains('Market'));
    expect(harness.out.toString(), isNot(contains('January rent')));
  });

  test('list combines with tag', () async {
    await harness.run(['list', '--category', 'food', '--tag', 'treat']);
    expect(harness.out.toString(), isNot(contains('Market')));
    expect(harness.out.toString(), contains('Bakery'));
  });

  test('report keeps one category', () async {
    await harness.run(['report', '--by', 'category', '--category', 'rent']);
    expect(harness.lines.skip(2), hasLength(1));
    expect(harness.lines.last, startsWith('rent'));
  });
}
