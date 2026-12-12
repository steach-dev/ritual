import 'package:args/command_runner.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  late Harness harness;
  setUp(
    () => harness = Harness(
      entries: [
        entry(1, '2026-01-05', -1250, 'food', note: 'Market', tags: {'weekly'}),
        entry(2, '2026-02-01', 240000, 'salary'),
      ],
    ),
  );

  test('prints every entry', () async {
    await harness.run(['list']);
    expect(harness.lines, hasLength(4));
    expect(harness.lines[3], contains('€2,400.00'));
  });

  test('--from filters', () async {
    await harness.run(['list', '--from', '2026-01-06']);
    expect(harness.out.toString(), isNot(contains('Market')));
  });

  test('--tag filters', () async {
    await harness.run(['list', '--tag', 'weekly']);
    expect(harness.out.toString(), isNot(contains('salary')));
  });

  test('nothing to show', () async {
    await harness.run(['list', '--tag', 'none']);
    expect(harness.lines.single, 'No entries.');
  });

  test('bad dates are usage errors', () {
    expect(
      harness.run(['list', '--from', 'soon']),
      throwsA(isA<UsageException>()),
    );
  });
}
