// A fresh copy compiles build_runner's builder (~30 s) on its first build.
@Tags(['slow'])
@Timeout(Duration(minutes: 3))
library;

import 'package:ritual/src/config/config.dart';
import 'package:ritual/src/detect/detect.dart';
import 'package:ritual/src/gates/analyze_gate.dart';
import 'package:ritual/src/gates/codegen_gate.dart';
import 'package:ritual/src/gates/gate.dart';
import 'package:ritual/src/toolchain/toolchain.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

const _profile = 'lib/features/profile/domain/profile.dart';

void main() {
  group('Given a committed copy of the riverpod + freezed fixture', () {
    final project = tempDirPerTest('ritual_codegen_');
    late AnalyzerBaseline baseline;
    late CodegenGate codegen;
    setUp(() async {
      copyFixture('flutter_riverpod_app', project());
      await resolveAndCommit(project(), tool: 'flutter');
      baseline = AnalyzerBaseline(await analyzeProject(project(), Toolchain()));
      codegen = CodegenGate(
        codegenCommand(detect(project()), const RitualConfig(), Toolchain()),
      );
    });

    void editProfile(String from, String to) => writeFile(
      project(),
      _profile,
      readFile(project(), _profile).replaceFirst(from, to),
    );

    group('When a freezed field is added and only analyze runs', () {
      late Verdict verdict;
      setUp(() async {
        editProfile('String? avatarUrl}', 'String? avatarUrl, int? age}');
        final results = await runGatesAt(project(), [
          const AnalyzeGate(),
        ], baseline: baseline);
        verdict = results.single.verdict;
      });

      test('Then analyze fails on the stale generated code', () {
        expect(verdict, Verdict.fail);
      });
    });

    group('When a freezed field is added and codegen runs before analyze', () {
      late List<GateResult> results;
      setUp(() async {
        editProfile('String? avatarUrl}', 'String? avatarUrl, int? age}');
        results = await runGatesAt(project(), [
          codegen,
          const AnalyzeGate(),
        ], baseline: baseline);
      });

      test('Then codegen and analyze both pass', () {
        expect(
          [for (final result in results) result.verdict],
          [Verdict.pass, Verdict.pass],
          reason: results.map((result) => result.detail).join('\n'),
        );
      });
    });

    group('When only a file without generated parts changes', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/core/theme/app_theme.dart', '// theme\n');
        result = (await runGatesAt(project(), [
          codegen,
        ], baseline: baseline)).single;
      });

      test('Then codegen is skipped', () {
        expect(result.verdict, Verdict.skip);
      });
    });

    group('When the freezed source no longer parses', () {
      late GateResult result;
      setUp(() async {
        editProfile('= _Profile;', '= ;');
        result = (await runGatesAt(project(), [
          codegen,
        ], baseline: baseline)).single;
      });

      test('Then the digest equals test/goldens/digest_codegen.txt', () {
        expectGolden(result.detail, 'test/goldens/digest_codegen.txt');
      });
    });
  });

  group('Given the dart_pkg fixture, which has no codegen', () {
    group('When its codegen command is resolved', () {
      late List<String>? command;
      setUp(() {
        command = codegenCommand(
          detect(fixtureDir('dart_pkg')),
          const RitualConfig(),
          Toolchain(),
        );
      });

      test('Then there is none, so G1 skips', () {
        expect(command, isNull);
      });
    });

    group('When the config overrides the codegen command', () {
      late List<String>? command;
      setUp(() {
        command = codegenCommand(
          detect(fixtureDir('dart_pkg')),
          const RitualConfig(codegenCommand: 'make  generate'),
          Toolchain(),
        );
      });

      test('Then the override is used, split into arguments', () {
        expect(command, ['make', 'generate']);
      });
    });
  });
}
