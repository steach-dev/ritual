import 'package:args/command_runner.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('spend records a negative amount', () async {
    final harness = Harness();
    await harness.run([
      'spend',
      '12.50',
      'Food',
      '--note',
      'Market',
      '-t',
      'weekly',
    ]);
    final saved = harness.store.entries.single;
    expect(
      [saved.amountCents, saved.category, saved.note],
      [-1250, 'food', 'Market'],
    );
    expect(saved.tags, {'weekly'});
    expect(harness.lines.single, 'Added #1: -€12.50 food on 2026-03-15');
  });

  test('earn records a positive amount on the given date', () async {
    final harness = Harness();
    await harness.run(['earn', '2400', 'salary', '--date', 'yesterday']);
    expect(harness.store.entries.single.date, DateTime(2026, 3, 14));
  });

  test('bad input is a usage error', () async {
    final harness = Harness();
    expect(
      harness.run(['spend', 'ten', 'food']),
      throwsA(isA<UsageException>()),
    );
    expect(harness.run(['spend', '5']), throwsA(isA<UsageException>()));
    expect(harness.run(['spend', '0', 'food']), throwsA(isA<UsageException>()));
  });
}
