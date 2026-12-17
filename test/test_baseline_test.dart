import 'dart:io';

import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

const _lib = 'lib/answer.dart';

String _answer(int value) => 'int answer() => $value;\n';

const _test = '''
import 'package:dart_pkg/answer.dart';
import 'package:test/test.dart';

void main() {
  test('Then it answers 42', () => expect(answer(), 42));
}
''';

Future<GateResult> _tests(Directory root) async => (await runGatesAt(root, [
  TestsGate(TestRunner.dart, TestReport()),
], baseline: AnalyzerBaseline.empty)).single;

void main() {
  group('Given a package with a test that already fails on the base commit', () {
    final project = tempDirPerTest('ritual_old_failure_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      writeFile(project(), '.gitignore', '.dart_tool/\n');
      writeFile(project(), _lib, _answer(1));
      writeFile(project(), 'test/answer_test.dart', _test);
      await resolveAndCommit(project());
    });

    group('When the tests gate runs without a change', () {
      late GateResult result;
      setUp(() async => result = await _tests(project()));

      test('Then it warns instead of blocking', () {
        expect(result.verdict, Verdict.warn, reason: result.detail);
      });
    });

    group('When the change makes that test fail differently', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), _lib, "String answer() => 'none';\n");
        result = await _tests(project());
      });

      test('Then it fails', () {
        expect(result.verdict, Verdict.fail, reason: result.detail);
      });
    });

    group('When the change adds another failing test', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'test/new_test.dart',
          "import 'package:test/test.dart';\n"
              "void main() => test('Then new breakage', () => expect(1, 2));\n",
        );
        result = await _tests(project());
      });

      test('Then only the new one fails the gate', () {
        expect(result.failures.map((failure) => failure.code), [
          'Then new breakage',
        ]);
      });
    });
  });
}
