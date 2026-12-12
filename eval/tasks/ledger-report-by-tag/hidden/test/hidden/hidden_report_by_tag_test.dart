import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  late Harness harness;
  setUp(() async {
    harness = Harness(
      entries: [
        entry(1, '2026-01-05', -1000, 'groceries', tags: {'weekly'}),
        entry(2, '2026-01-06', -15000, 'train', tags: {'travel', 'work'}),
        entry(3, '2026-01-07', -500, 'groceries', tags: {'weekly'}),
        entry(4, '2026-01-08', 240000, 'salary'),
      ],
    );
    await harness.run(['report', '--by', 'tag']);
  });

  String row(String tag) =>
      harness.lines.firstWhere((line) => line.startsWith(tag));

  test('header', () {
    expect(harness.lines.first, matches(RegExp(r'^Tag\s+Total$')));
  });

  test('sums per tag, multi-tag entries count toward each', () {
    expect(row('weekly'), endsWith('-€15.00'));
    expect(row('travel'), endsWith('-€150.00'));
    expect(row('work'), endsWith('-€150.00'));
  });

  test('untagged row last', () {
    expect(harness.lines.last, startsWith('(untagged)'));
    expect(harness.lines.last, endsWith('€2,400.00'));
  });

  test('sorted by tag', () {
    final tags = [
      for (final line in harness.lines.skip(2)) line.split(' ').first,
    ];
    expect(tags, ['travel', 'weekly', 'work', '(untagged)']);
  });
}
