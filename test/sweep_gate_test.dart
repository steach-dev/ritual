@Tags(['slow'])
library;

import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/sweep_gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

const _page = 'lib/counter/counter_page.dart';
const _appBar = "      appBar: AppBar(title: const Text('Counter')),";
const _longRow =
    "Row(children: [Text('A label that is quite long'), "
    "Text('and its value that is long too')])";

/// Adds [bottomBar] under the counter page's app bar.
void _seed(Directory root, String bottomBar) => writeFile(
  root,
  _page,
  readFile(
    root,
    _page,
  ).replaceFirst(_appBar, '$_appBar\n      bottomNavigationBar: $bottomBar,'),
);

Future<GateResult> _sweep(
  Directory root, {
  List<UiTarget> targets = const [(name: 'CounterPage', isNew: false)],
  List<Criterion> criteria = const [],
  List<TestOutcome> outcomes = const [],
  RitualConfig config = const RitualConfig(),
}) async {
  final report = TestReport()
    ..outcomes = outcomes
    ..touched = {for (final outcome in outcomes) outcome.file};
  final results = await runGatesAt(
    root,
    [SweepGate(detect(root), targets, criteria, report)],
    baseline: AnalyzerBaseline.empty,
    config: config,
  );
  return results.single;
}

void main() {
  group('Given a resolved, committed copy of the bloc fixture', () {
    final project = tempDirPerTest('ritual_sweep_');
    setUp(() async {
      copyFixture('flutter_bloc_app', project());
      await resolveAndCommit(project(), tool: 'flutter');
    });

    group('When a row that only fits at text scale 1 is swept', () {
      late GateResult result;
      setUp(() async {
        _seed(project(), 'const $_longRow');
        result = await _sweep(project());
      });

      test('Then the overflow at 360x640 with text scale 2 fails G8', () {
        expect(
          result.detail,
          contains(
            '- [sweep 360x640@2.0] counter page matches golden after one tap: '
            'A RenderFlex overflowed by',
          ),
        );
      });

      test('Then text scale 1 fits: real fonts, not the wider test font', () {
        expect(result.detail, isNot(contains('[sweep 360x640@1.0]')));
      });

      test('Then the generated wrapper is gone afterwards', () {
        expect(File('${project().path}/$sweepTestPath').existsSync(), isFalse);
      });
    });

    group('When the same labels wrap instead of overflowing', () {
      late GateResult result;
      setUp(() async {
        _seed(project(), 'const ${_longRow.replaceFirst('Row(', 'Wrap(')}');
        result = await _sweep(project());
      });

      test('Then G8 passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When an unlabeled tap target is swept', () {
      late GateResult result;
      setUp(() async {
        _seed(
          project(),
          'GestureDetector(onTap: () {}, child: const SizedBox(height: 48))',
        );
        result = await _sweep(project());
      });

      test('Then G8 fails on the accessibility guidelines', () {
        expect(result.failures.map((failure) => failure.code).toSet(), {
          SweepIssue.accessibility.code,
        });
      });
    });

    group(
      'When an unlabeled tap target is swept with labels guideline disabled',
      () {
        late GateResult result;
        setUp(() async {
          _seed(
            project(),
            'GestureDetector(onTap: () {}, child: const SizedBox(height: 48))',
          );
          result = await _sweep(
            project(),
            config: const RitualConfig(
              ui: UiConfig(guidelines: [SweepGuideline.tapTarget]),
            ),
          );
        });

        test('Then G8 passes without checking labels', () {
          expect(result.verdict, Verdict.pass, reason: result.detail);
        });
      },
    );

    group(
      'When isolate_per_file is enabled with two swept widget test files',
      () {
        late GateResult result;
        setUp(() async {
          writeFile(
            project(),
            'test/counter_extra_test.dart',
            readFile(project(), 'test/counter_test.dart'),
          );
          result = await _sweep(
            project(),
            config: const RitualConfig(ui: UiConfig(isolatePerFile: true)),
          );
        });

        test('Then G8 runs each test file independently and passes', () {
          expect(result.verdict, Verdict.pass, reason: result.detail);
        });
      },
    );

    group(
      'When the only target is new but a widget_test criterion names a test',
      () {
        late GateResult result;
        setUp(() async {
          _seed(project(), 'const $_longRow');
          result = await _sweep(
            project(),
            targets: const [(name: 'CounterBadge', isNew: true)],
            criteria: const [
              Criterion(
                id: 'A1',
                text: 'The badge shows.',
                verify: CriterionCheck.widgetTest,
              ),
            ],
            outcomes: const [
              TestOutcome(
                name: 'A1: counter badge shows',
                file: 'test/counter_test.dart',
                passed: true,
              ),
            ],
          );
        });

        test("Then the criterion's test file is swept", () {
          expect(result.verdict, Verdict.fail, reason: result.detail);
        });
      },
    );

    group('When no contract targets exist and a widget overflows', () {
      late GateResult autoResult;
      late GateResult disabledResult;
      setUp(() async {
        _seed(project(), 'const $_longRow');
        autoResult = await _sweep(project(), targets: const []);
        disabledResult = await _sweep(
          project(),
          targets: const [],
          config: const RitualConfig(ui: UiConfig(autoSweep: false)),
        );
      });

      test(
        'Then zero-contract auto-sweep catches the overflow unless disabled',
        () {
          expect(autoResult.verdict, Verdict.fail, reason: autoResult.detail);
          expect(autoResult.detail, contains('A RenderFlex overflowed by'));
          expect(disabledResult.verdict, Verdict.skip);
        },
      );
    });

    group('When no contract targets exist and only a pure unit test changes', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'test/math_test.dart',
          "import 'package:test/test.dart';\nvoid main() => test('Then adds', () => expect(1 + 1, 2));\n",
        );
        result = await _sweep(project(), targets: const []);
      });

      test('Then auto-sweep skips non-widget tests cleanly', () {
        expect(result.verdict, Verdict.skip);
        expect(result.detail, 'no changed widget tests');
      });
    });
  });
}
