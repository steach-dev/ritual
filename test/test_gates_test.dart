@Tags(['slow'])
library;

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/layers_gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

const _slugify = 'lib/src/slugify.dart';
const _slugifyTest =
    'test/slugify_test.dart|slugify joins alphanumeric runs with hyphens';

/// `lib/src` is the core; the library file is the public API on top of it.
const _layered = RitualConfig(
  layers: [
    Layer(name: 'core', paths: ['lib/src/**']),
    Layer(name: 'api', paths: ['lib/dart_pkg.dart'], mayImport: ['core']),
  ],
);

const _criterion = Criterion(
  id: 'A1',
  text: 'slugify drops punctuation',
  verify: CriterionCheck.unitTest,
);

/// Fails on its first run in a project and passes afterwards.
const _flakyTest = '''
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('Then A1: slugify drops punctuation', () {
    final marker = File('.dart_tool/flaky_marker');
    if (!marker.existsSync()) {
      marker.writeAsStringSync('ran');
      fail('first run');
    }
  });
}
''';

const _criterionTest = '''
import 'package:dart_pkg/dart_pkg.dart';
import 'package:test/test.dart';

void main() {
  test('Then A1: slugify drops punctuation', () {
    expect(slugify('a!b'), 'a-b');
  });
}
''';

void main() {
  group('Given a committed copy of dart_pkg', () {
    final project = tempDirPerTest('ritual_test_gates_');
    late TestReport report;
    setUp(() async {
      copyFixture('dart_pkg', project());
      await resolveAndCommit(project());
      report = TestReport();
    });

    Future<List<GateResult>> gate(
      List<Gate> gates, {
      RitualConfig config = const RitualConfig(),
      bool affected = false,
    }) async => runGatesAt(
      project(),
      gates,
      baseline: AnalyzerBaseline.empty,
      config: config,
      affected: affected,
    );

    List<Gate> testAndContract() => [
      TestsGate(TestRunner.dart, report),
      ContractGate([_criterion], report),
    ];

    group('When a core file starts importing the api layer', () {
      late List<String> keys;
      setUp(() async {
        writeFile(
          project(),
          _slugify,
          "import 'package:dart_pkg/dart_pkg.dart';\n\n"
          '${readFile(project(), _slugify)}',
        );
        keys = fingerprint(await gate([const LayersGate()], config: _layered));
      });

      test('Then G5 fails on that import', () {
        expect(keys, ['layers|lib/src/slugify.dart|imports_api']);
      });
    });

    group('When the api file changes but keeps importing only core', () {
      late Verdict verdict;
      setUp(() async {
        writeFile(
          project(),
          'lib/dart_pkg.dart',
          '${readFile(project(), 'lib/dart_pkg.dart')}// touched\n',
        );
        verdict = (await gate([
          const LayersGate(),
        ], config: _layered)).single.verdict;
      });

      test('Then G5 passes', () {
        expect(verdict, Verdict.pass);
      });
    });

    group('When a file violates declarative custom rules in ritual.yaml', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'lib/src/noisy.dart',
          "import 'dart:io';\n\nvoid log(String text) {\n  print(text);\n  stdout.writeln(text);\n}\n",
        );
        result = (await gate(
          [const LayersGate()],
          config: const RitualConfig(
            rules: [
              CustomRule(
                id: 'no-dart-io',
                paths: ['lib/**'],
                forbidImport: ['dart:io'],
                message: 'Keep core platform-independent.',
              ),
              CustomRule(
                id: 'no-print',
                paths: ['lib/**'],
                forbidCall: ['print'],
                message: 'Use a logger instead of print().',
              ),
            ],
          ),
        )).single;
      });

      test('Then G5 blocks both the forbidden import and forbidden call', () {
        expect(result.verdict, Verdict.fail);
        expect(
          fingerprint([result]),
          unorderedEquals([
            'layers|lib/src/noisy.dart|rule_no-dart-io',
            'layers|lib/src/noisy.dart|rule_no-print',
          ]),
        );
      });
    });

    group('When slugify breaks', () {
      late List<GateResult> results;
      setUp(() async {
        writeFile(
          project(),
          _slugify,
          'String slugify(String input) => input;\n',
        );
        results = await gate([TestsGate(TestRunner.dart, report)]);
      });

      test('Then G6 fails on the slugify test', () {
        expect(fingerprint(results), ['tests|$_slugifyTest']);
      });
      test('Then the digest equals test/goldens/digest_tests.txt', () {
        expectGolden(results.single.detail, 'test/goldens/digest_tests.txt');
      });
    });

    group('When a new test file fails', () {
      late String detail;
      setUp(() async {
        writeFile(
          project(),
          'test/new_test.dart',
          "import 'package:test/test.dart';\n\n"
              "void main() => test('Then new', () => fail('red'));\n",
        );
        detail = (await gate([
          TestsGate(TestRunner.dart, report),
        ])).single.detail;
      });

      test('Then it fails among the affected tests, before the full suite', () {
        expect(
          detail,
          startsWith('GATE tests FAILED (1 of 1 tests, affected tests)'),
        );
      });
    });

    group('When an unaffected test fails and the change is elsewhere', () {
      late List<String> keys;
      setUp(() async {
        writeFile(
          project(),
          'test/other_test.dart',
          "import 'dart:io';\n\n"
              "import 'package:test/test.dart';\n\n"
              "void main() => test(\n"
              "  'Then other',\n"
              "  () => expect(File('flag.txt').readAsStringSync(), 'ok'),\n"
              ");\n",
        );
        // The test reads a file, so no import ties it to the change below.
        writeFile(project(), 'flag.txt', 'ok');
        await runOrThrow(project(), 'git', ['add', '.']);
        await runOrThrow(project(), 'git', [
          '-c', 'user.name=ritual', '-c', 'user.email=ritual@example.com', //
          'commit', '--quiet', '--no-gpg-sign', '-m', 'other test',
        ]);
        writeFile(project(), 'flag.txt', 'broken');
        writeFile(
          project(),
          _slugify,
          '${readFile(project(), _slugify)}// touched\n',
        );
        keys = fingerprint(await gate([TestsGate(TestRunner.dart, report)]));
      });

      test(
        'Then the full suite runs after the affected tests and G6 fails',
        () {
          expect(keys, ['tests|test/other_test.dart|Then other']);
        },
      );
    });

    group(
      'When an unaffected test fails and affected mode runs on another change',
      () {
        late GateResult result;
        setUp(() async {
          writeFile(
            project(),
            'test/other_test.dart',
            "import 'dart:io';\n\n"
                "import 'package:test/test.dart';\n\n"
                "void main() => test(\n"
                "  'Then other',\n"
                "  () => expect(File('flag.txt').readAsStringSync(), 'ok'),\n"
                ");\n",
          );
          writeFile(project(), 'flag.txt', 'ok');
          await runOrThrow(project(), 'git', ['add', '.']);
          await runOrThrow(project(), 'git', [
            '-c', 'user.name=ritual', '-c', 'user.email=ritual@example.com', //
            'commit', '--quiet', '--no-gpg-sign', '-m', 'other test',
          ]);
          writeFile(project(), 'flag.txt', 'broken');
          writeFile(
            project(),
            _slugify,
            '${readFile(project(), _slugify)}// touched\n',
          );
          result = (await gate([
            TestsGate(TestRunner.dart, report),
          ], affected: true)).single;
        });

        test('Then G6 stops after the passing affected tests', () {
          expect(result.verdict, Verdict.pass);
        });
      },
    );

    group('When a criterion test fails only on its first run', () {
      late List<GateResult> results;
      setUp(() async {
        writeFile(project(), 'test/criterion_test.dart', _flakyTest);
        results = await gate(testAndContract());
      });

      test('Then G6 warns that the test is flaky', () {
        expect(results.first.verdict, Verdict.warn);
      });
      test('Then G7 does not accept the flaky test as evidence', () {
        expect(fingerprint(results), ['contract|A1|test_failed']);
      });
    });

    group('When the criterion has a passing test named after it', () {
      late List<Verdict> verdicts;
      setUp(() async {
        writeFile(project(), 'test/criterion_test.dart', _criterionTest);
        verdicts = [
          for (final result in await gate(testAndContract())) result.verdict,
        ];
      });

      test('Then G6 and G7 pass', () {
        expect(verdicts, [Verdict.pass, Verdict.pass]);
      });
    });

    group(
      'When the only test named after the criterion is already committed',
      () {
        late List<String> keys;
        setUp(() async {
          writeFile(project(), 'test/criterion_test.dart', _criterionTest);
          await commitAll(project());
          writeFile(
            project(),
            _slugify,
            '${readFile(project(), _slugify)}// touched\n',
          );
          keys = fingerprint(await gate(testAndContract()));
        });

        test('Then G7 does not accept the earlier test as evidence', () {
          expect(keys, ['contract|A1|no_test']);
        });
      },
    );

    group('When no test is named after the criterion', () {
      late List<String> keys;
      setUp(() async {
        writeFile(
          project(),
          _slugify,
          '${readFile(project(), _slugify)}// touched\n',
        );
        keys = fingerprint(await gate(testAndContract()));
      });

      test('Then G7 fails for the missing test', () {
        expect(keys, ['contract|A1|no_test']);
      });
    });

    group('When a new public function is added without any covering test', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'lib/src/shout.dart',
          'String shout(String text) => text.toUpperCase();\n',
        );
        result = (await gate([TestsGate(TestRunner.dart, report)])).single;
      });

      test('Then G6 warns that the new public API lacks tests', () {
        expect(result.verdict, Verdict.warn);
        expect(
          result.detail,
          contains(
            'new public API without covering tests: shout (lib/src/shout.dart:1)',
          ),
        );
      });
    });

    group(
      'When a new public function lacks tests and require_for_new_public_api is false',
      () {
        late GateResult result;
        setUp(() async {
          writeFile(
            project(),
            'lib/src/shout.dart',
            'String shout(String text) => text.toUpperCase();\n',
          );
          result = (await gate(
            [TestsGate(TestRunner.dart, report)],
            config: const RitualConfig(requireTestsForNewPublicApi: false),
          )).single;
        });

        test('Then G6 passes without warning', () {
          expect(result.verdict, Verdict.pass, reason: result.detail);
        });
      },
    );
  });
}
