import 'dart:io';

import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';
import 'package:test/test.dart';

import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

/// A toolchain whose commands exit with an error and print nothing to stdout.
class _BrokenToolchain extends Toolchain {
  @override
  List<String> get dart => const ['false'];
}

Future<GateResult> _run(Directory root, Gate gate) async => (await runGatesAt(
  root,
  [gate],
  baseline: AnalyzerBaseline.empty,
  toolchain: _BrokenToolchain(),
)).single;

void main() {
  group('Given a project whose toolchain cannot run', () {
    final project = tempDirPerTest('ritual_broken_tool_');
    setUp(() async {
      writeFile(project(), 'pubspec.yaml', 'name: app\n');
      writeFile(project(), 'test/app_test.dart', 'void main() {}\n');
      await commitAll(project());
    });

    group('When the tests gate runs', () {
      late GateResult result;
      setUp(() async {
        result = await _run(
          project(),
          TestsGate(TestRunner.dart, TestReport()),
        );
      });

      test('Then it fails', () {
        expect(result.verdict, Verdict.fail, reason: result.detail);
      });
    });

    group('When the analyze gate runs', () {
      late GateResult result;
      setUp(() async => result = await _run(project(), const AnalyzeGate()));

      test('Then it fails', () {
        expect(result.verdict, Verdict.fail, reason: result.detail);
      });
    });
  });
}
