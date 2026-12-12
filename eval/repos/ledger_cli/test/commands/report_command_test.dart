import 'package:args/command_runner.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  late Harness harness;
  setUp(
    () => harness = Harness(
      entries: [
        entry(1, '2026-01-05', -1250, 'food'),
        entry(2, '2026-02-01', 240000, 'salary'),
      ],
    ),
  );

  test('by month by default', () async {
    await harness.run(['report']);
    expect(harness.lines.first, startsWith('Month'));
    expect(harness.lines, hasLength(4));
  });

  test('by category', () async {
    await harness.run(['report', '--by', 'category']);
    expect(harness.lines.last, 'food      -€12.50  100.0%');
  });

  test('unknown grouping is a usage error', () {
    expect(
      harness.run(['report', '--by', 'week']),
      throwsA(isA<UsageException>()),
    );
  });
}
