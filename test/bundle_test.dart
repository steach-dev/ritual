import 'dart:io';

import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/run/bundle.dart';
import 'package:ritual_cli/src/run/run_state.dart';
import 'package:ritual_cli/src/runner/review.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:test/test.dart';

import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

const _contract = '''
id: shout
kind: feature
goal: Add shout.
acceptance:
  - id: A1
    text: shout uppercases its input.
    verify: unit_test
  - id: A2
    text: The CLI prints the shouted name.
    verify: probe
  - id: A3
    text: The API reads naturally.
    verify: review
scope:
  allow: ["lib/**", "test/**"]
probes:
  - {run: "dart run bin/shout.dart hi", criterion: A2, stdout_contains: HI}
''';

const _plan = {
  'steps': ['Add shout.', 'Test it.'],
  'files_to_change': <String>[],
  'files_to_create': ['lib/src/shout.dart', 'test/shout_test.dart'],
  'reuse': [
    {'symbol': 'slugify', 'file': 'lib/src/slugify.dart'},
  ],
  'tests': [
    {'criterion': 'A1', 'file': 'test/shout_test.dart', 'name': 'A1: shouts'},
  ],
  'risks': ['Unicode case mapping.'],
};

const _diffStat = '''
 lib/src/shout.dart   | 1 +
 test/shout_test.dart | 8 ++++++++
 2 files changed, 9 insertions(+)
''';

StageResult _stage(Stage stage, double cost, [String text = '']) => StageResult(
  stage: stage,
  outcome: StageOutcome.completed,
  text: text,
  usage: StageUsage(
    inputTokens: 1200,
    outputTokens: 300,
    costUsd: cost,
    turns: 4,
  ),
);

GateRecord _gate(GateId gate, Verdict verdict, [String detail = '']) =>
    GateRecord(
      gate: gate,
      verdict: verdict,
      duration: const Duration(milliseconds: 1500),
      detail: detail,
    );

RunState _green() => RunState(
  task: 'shout',
  base: '0123456789abcdef',
  run: 2,
  step: RunStep.done,
  status: RunStatus.green,
  plan: _plan,
  repairRounds: 1,
  fingerprints: [
    ['tests|test/shout_test.dart|A1: shouts'],
  ],
  stages: [
    _stage(Stage.plan, 0.1),
    _stage(Stage.implement, 0.4),
    _stage(Stage.repair, 0.2, 'Uppercased with toUpperCase.\nDetails…'),
    _stage(Stage.review, 0.1),
  ],
  gates: [
    _gate(GateId.guard, Verdict.pass),
    _gate(GateId.tests, Verdict.pass),
    _gate(GateId.probes, Verdict.pass),
    _gate(
      GateId.reuse,
      Verdict.warn,
      'lib/src/shout.dart: shout looks like slugify',
    ),
  ],
  tests: const [
    TestOutcome(name: 'A1: shouts', file: 'test/shout_test.dart', passed: true),
  ],
  findings: const [
    Finding(
      criterion: null,
      severity: FindingSeverity.note,
      file: 'lib/src/shout.dart',
      line: 1,
      text: 'Consider a doc comment.',
    ),
  ],
  spentUsd: 0.8,
  elapsed: const Duration(minutes: 3, seconds: 7),
);

RunState _blocked() => RunState(
  task: 'shout',
  base: '0123456789abcdef',
  step: RunStep.gates,
  status: RunStatus.blocked,
  reason: 'same failure twice',
  plan: _plan,
  repairRounds: 1,
  fingerprints: [
    ['tests|test/shout_test.dart|A1: shouts'],
    ['tests|test/shout_test.dart|A1: shouts'],
  ],
  digest: "Expected: 'HI'\n  Actual: 'hi'",
  stages: [
    _stage(Stage.plan, 0.1),
    _stage(Stage.implement, 0.4),
    _stage(Stage.repair, 0.2, 'Tried trimming the input.'),
  ],
  gates: [
    _gate(GateId.guard, Verdict.pass),
    _gate(GateId.tests, Verdict.fail, "Expected: 'HI'"),
    _gate(GateId.probes, Verdict.skip, 'after tests failed'),
  ],
  tests: const [
    TestOutcome(
      name: 'A1: shouts',
      file: 'test/shout_test.dart',
      passed: false,
    ),
  ],
  spentUsd: 0.7,
  elapsed: const Duration(minutes: 1, seconds: 2),
);

RunState _aborted() => RunState(
  task: 'shout',
  base: '0123456789abcdef',
  step: RunStep.implement,
  status: RunStatus.aborted,
  reason: 'interrupted',
  plan: _plan,
  stages: [_stage(Stage.plan, 0.1)],
  spentUsd: 0.1,
  elapsed: const Duration(seconds: 40),
);

void main() {
  group('Given a contract with a test, a probe and a review criterion', () {
    late Contract contract;
    setUp(
      () => contract = (parseContract(_contract) as ContractParsed).contract,
    );

    group('When the bundle of a green run is rendered', () {
      late String bundle;
      setUp(() => bundle = bundleMarkdown(_green(), contract, _diffStat));

      test('Then it equals test/goldens/bundle_green.md', () {
        expectGolden(bundle, 'test/goldens/bundle_green.md');
      });
    });

    group('When the bundle of a blocked run is rendered', () {
      late String bundle;
      setUp(() => bundle = bundleMarkdown(_blocked(), contract, _diffStat));

      test('Then it equals test/goldens/bundle_blocked.md', () {
        expectGolden(bundle, 'test/goldens/bundle_blocked.md');
      });
    });

    group(
      'When the bundle of a run aborted while implementing is rendered',
      () {
        late String bundle;
        setUp(() => bundle = bundleMarkdown(_aborted(), contract, ''));

        test('Then it equals test/goldens/bundle_aborted.md', () {
          expectGolden(bundle, 'test/goldens/bundle_aborted.md');
        });
      },
    );
  });

  group('Given a run whose live gate left a screenshot', () {
    final root = tempDirPerTest('ritual_bundle_shot_');
    late File screenshot;
    setUp(
      () =>
          screenshot = File('${root().path}/live.png')
            ..writeAsBytesSync([137, 80, 78, 71]),
    );

    group('When the bundle is written', () {
      late File bundle;
      setUp(
        () => bundle = writeBundle(
          root(),
          _green(),
          (parseContract(_contract) as ContractParsed).contract,
          (stat: _diffStat, patch: ''),
          screenshot: screenshot,
        ),
      );

      test('Then the bundle shows the copied image', () {
        final copy = File('${bundle.parent.path}/live.png');
        expect(
          (
            copy.existsSync(),
            bundle.readAsStringSync().contains('](live.png)'),
          ),
          (true, true),
        );
      });
    });
  });

  group('Given a task with bundles 1 and 3 and a stray folder', () {
    final root = tempDirPerTest('ritual_bundle_');
    setUp(() {
      for (final name in ['1', '3', 'notes']) {
        Directory(
          '${root().path}/.ritual/runs/shout/$name',
        ).createSync(recursive: true);
      }
    });

    group('When the next run number is chosen', () {
      late int run;
      setUp(() => run = nextRun(root(), 'shout'));

      test('Then it is one past the highest bundle', () {
        expect(run, 4);
      });
    });
  });
}
