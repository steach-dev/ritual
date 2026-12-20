import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/custom_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

void main() {
  group('Given a committed copy of dart_pkg', () {
    final project = tempDirPerTest('ritual_custom_gate_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      await commitAll(project());
    });

    Future<GateResult> runCustom(List<CustomGateConfig> customGates) async =>
        (await runGatesAt(
          project(),
          [const CustomGatesGate()],
          baseline: AnalyzerBaseline.empty,
          config: RitualConfig(customGates: customGates),
        )).single;

    group('When no custom gates are configured', () {
      late GateResult result;
      setUp(() async => result = await runCustom(const []));

      test('Then G13 skips cleanly', () {
        expect(result.verdict, Verdict.skip);
        expect(result.detail, 'no custom gates');
      });
    });

    group('When a passing custom gate runs', () {
      late GateResult result;
      setUp(
        () async => result = await runCustom(const [
          CustomGateConfig(name: 'dart-version', run: 'dart --version'),
        ]),
      );

      test('Then G13 passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When a blocking custom gate exits non-zero', () {
      late GateResult result;
      setUp(
        () async => result = await runCustom(const [
          CustomGateConfig(name: 'check', run: 'exit 2'),
        ]),
      );

      test('Then G13 fails with the gate name and exit code', () {
        expect(result.verdict, Verdict.fail);
        expect(fingerprint([result]), ['custom|check|exit_2']);
      });
    });

    group('When a non-blocking custom gate exits non-zero', () {
      late GateResult result;
      setUp(
        () async => result = await runCustom(const [
          CustomGateConfig(name: 'dcm', run: 'exit 1', blocking: false),
        ]),
      );

      test('Then G13 warns without blocking', () {
        expect(result.verdict, Verdict.warn);
        expect(result.detail, contains('- dcm (exit 1): exit 1'));
      });
    });
  });
}
