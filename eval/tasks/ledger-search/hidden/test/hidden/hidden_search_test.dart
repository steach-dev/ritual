import 'package:args/command_runner.dart';
import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  late Harness harness;
  setUp(
    () => harness = Harness(
      entries: [
        entry(1, '2026-01-05', -450, 'cafe', note: 'Flat white'),
        entry(2, '2026-01-06', -380, 'food', note: 'Coffee beans'),
        entry(3, '2026-01-01', -90000, 'rent', note: 'January'),
      ],
    ),
  );

  test('matches notes, any case, in the list table', () async {
    await harness.run(['search', 'COFFEE']);
    expect(harness.lines.first, startsWith('ID'));
    expect(harness.out.toString(), contains('Coffee beans'));
    expect(harness.out.toString(), isNot(contains('January')));
  });

  test('matches categories', () async {
    await harness.run(['search', 'caf']);
    expect(harness.out.toString(), contains('Flat white'));
    expect(harness.out.toString(), isNot(contains('Coffee beans')));
  });

  test('no match', () async {
    await harness.run(['search', 'zzz']);
    expect(harness.lines.single, 'No entries.');
  });

  test('text is required', () {
    expect(harness.run(['search']), throwsA(isA<UsageException>()));
  });
}
