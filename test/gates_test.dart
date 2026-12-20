@Tags(['slow'])
library;

import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/guard_gate.dart';
import 'package:ritual_cli/src/gates/rewrite_gates.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

/// Analyzer debt committed in the base: a warning and a deprecated member.
const _legacy = '''
@Deprecated('use slugify')
String oldSlug(String text) => text;

int debt() {
  final unused = 1;
  return 2;
}
''';

const _model = 'class Model {}\n';
const _generated = "part of 'model.dart';\n";
const _gates = [GuardGate(), FormatGate(), FixGate(), AnalyzeGate()];

void main() {
  group('Given a committed copy of dart_pkg with analyzer debt', () {
    final project = tempDirPerTest('ritual_gates_');
    late AnalyzerBaseline baseline;
    setUp(() async {
      copyFixture('dart_pkg', project());
      writeFile(
        project(),
        'analysis_options.yaml',
        'include: package:lints/recommended.yaml\n'
            'linter:\n  rules:\n    - deprecated_member_use_from_same_package\n',
      );
      writeFile(project(), 'lib/src/legacy.dart', _legacy);
      writeFile(project(), 'lib/src/model.dart', _model);
      writeFile(project(), 'lib/src/model.g.dart', _generated);
      await resolveAndCommit(project());
      baseline = AnalyzerBaseline(await analyzeProject(project(), Toolchain()));
    });

    Future<List<GateResult>> gate(
      List<Gate> gates, {
      TaskScope? scope,
      bool fix = false,
      RitualConfig config = const RitualConfig(),
    }) => runGatesAt(
      project(),
      gates,
      baseline: baseline,
      scope: scope,
      fix: fix,
      config: config,
    );

    group('When a generated file is edited without its source', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'lib/src/model.g.dart',
          '$_generated// hand edit\n',
        );
        result = (await gate([const GuardGate()])).single;
      });

      test('Then the guard digest equals test/goldens/digest_guard.txt', () {
        expectGolden(result.detail, 'test/goldens/digest_guard.txt');
      });
    });

    group('When a generated file changes together with its source', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'lib/src/model.dart',
          'class Model {\n  int? id;\n}\n',
        );
        writeFile(
          project(),
          'lib/src/model.g.dart',
          '$_generated// regenerated\n',
        );
        result = (await gate([const GuardGate()])).single;
      });

      test('Then the guard passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When a file outside the task scope changes', () {
      late List<String> keys;
      setUp(() async {
        writeFile(project(), 'lib/dart_pkg.dart', '// out of scope\n');
        writeFile(project(), 'lib/src/slugify.dart', '// in scope\n');
        keys = fingerprint(
          await gate(
            [const GuardGate()],
            scope: (allow: ['lib/src/**'], denyNewDependencies: false),
          ),
        );
      });

      test('Then only that file fails as out of scope', () {
        expect(keys, ['guard|lib/dart_pkg.dart|out_of_scope']);
      });
    });

    group('When a dependency is added to a task that denies new ones', () {
      late List<String> keys;
      setUp(() async {
        final pubspec = File('${project().path}/pubspec.yaml');
        pubspec.writeAsStringSync(
          pubspec.readAsStringSync().replaceFirst(
            'dev_dependencies:',
            'dependencies:\n  path: any\ndev_dependencies:',
          ),
        );
        keys = fingerprint(
          await gate(
            [const GuardGate()],
            scope: (allow: ['**'], denyNewDependencies: true),
          ),
        );
      });

      test('Then the new dependency fails the guard', () {
        expect(keys, ['guard|pubspec.yaml|new_dependency']);
      });
    });

    group('When the guard fails and every gate is run', () {
      late List<Verdict> verdicts;
      setUp(() async {
        writeFile(
          project(),
          'lib/src/model.g.dart',
          '$_generated// hand edit\n',
        );
        verdicts = [for (final result in await gate(_gates)) result.verdict];
      });

      test('Then every later gate is skipped', () {
        expect(verdicts, [
          Verdict.fail,
          Verdict.skip,
          Verdict.skip,
          Verdict.skip,
        ]);
      });
    });

    group('When a badly formatted file is checked in read-only mode', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/src/extra.dart', 'int  answer( )=>42;\n');
        result = (await gate([const FormatGate()])).single;
      });

      test('Then the format gate warns without rewriting the file', () {
        expect(
          result.detail,
          'needs formatting: lib/src/extra.dart (run `ritual verify --fix`)',
        );
        expect(
          readFile(project(), 'lib/src/extra.dart'),
          'int  answer( )=>42;\n',
        );
      });
    });

    group('When a badly formatted file is checked with fix enabled', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/src/extra.dart', 'int  answer( )=>42;\n');
        result = (await gate([const FormatGate()], fix: true)).single;
      });

      test('Then the format gate warns that it formatted the file', () {
        expect(result.detail, 'formatted lib/src/extra.dart');
      });
      test('Then the file is left formatted', () {
        expect(
          readFile(project(), 'lib/src/extra.dart'),
          'int answer() => 42;\n',
        );
      });
    });

    group('When a changed file has a fixable lint and fix is enabled', () {
      setUp(() async {
        writeFile(
          project(),
          'lib/src/extra.dart',
          'Object make() => new Object();\n',
        );
        await gate([const FixGate()], fix: true);
      });

      test('Then the fix gate rewrites it', () {
        expect(
          readFile(project(), 'lib/src/extra.dart'),
          'Object make() => Object();\n',
        );
      });
    });

    group('When the change adds a type error', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'lib/src/extra.dart',
          "int answer() => 'forty-two';\n",
        );
        result = (await gate([const AnalyzeGate()])).single;
      });

      test(
        'Then the analyze digest equals test/goldens/digest_analyze.txt',
        () {
          expectGolden(result.detail, 'test/goldens/digest_analyze.txt');
        },
      );
    });

    group('When the change adds no diagnostic beyond the debt', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/src/extra.dart', 'int answer() => 42;\n');
        result = (await gate([const AnalyzeGate()])).single;
      });

      test('Then the analyze gate passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When a new line calls the deprecated member', () {
      late List<String> keys;
      setUp(() async {
        writeFile(
          project(),
          'lib/src/extra.dart',
          "import 'package:dart_pkg/src/legacy.dart';\n\n"
              "String title() => oldSlug('x');\n",
        );
        keys = fingerprint(await gate([const AnalyzeGate()]));
      });

      test('Then the info-level deprecation fails the analyze gate', () {
        expect(keys, [
          'analyze|lib/src/extra.dart|deprecated_member_use_from_same_package',
        ]);
      });
    });

    group(
      'When an existing test case is deleted from test/slugify_test.dart',
      () {
        late GateResult standardResult;
        late GateResult relaxedResult;
        setUp(() async {
          writeFile(
            project(),
            'test/slugify_test.dart',
            "import 'package:test/test.dart';\nvoid main() {}\n",
          );
          standardResult = (await gate([const GuardGate()])).single;
          relaxedResult = (await gate(
            [const GuardGate()],
            config: const RitualConfig(
              enforcement: EnforcementConfig(preset: EnforcementPreset.relaxed),
            ),
          )).single;
        });

        test('Then G0 blocks under standard and warns under relaxed', () {
          expect(standardResult.verdict, Verdict.fail);
          expect(fingerprint([standardResult]), [
            'guard|test/slugify_test.dart|test_weakened',
          ]);
          expect(relaxedResult.verdict, Verdict.warn);
        });
      },
    );

    group('When skip: true is added to an existing test', () {
      late GateResult result;
      setUp(() async {
        final original = readFile(project(), 'test/slugify_test.dart');
        writeFile(
          project(),
          'test/slugify_test.dart',
          original.replaceFirst('});', '}, skip: true);'),
        );
        result = (await gate([const GuardGate()])).single;
      });

      test('Then G0 blocks with test_weakened', () {
        expect(result.verdict, Verdict.fail);
        expect(result.detail, contains('removed or skipped existing test'));
      });
    });

    group('When unformatted code is checked under enforce.preset: strict', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/src/messy.dart', 'int   messy(  )=>1;\n');
        result = (await gate(
          [const FormatGate()],
          config: const RitualConfig(
            enforcement: EnforcementConfig(preset: EnforcementPreset.strict),
          ),
        )).single;
      });

      test('Then G2 fails instead of warning', () {
        expect(result.verdict, Verdict.fail);
      });
    });
  });

  group('Given Windows-style machine diagnostics from dart analyze', () {
    late List<Diagnostic> parsed;
    group('When parseMachineDiagnostics runs with backslash paths and CRLF', () {
      setUp(() {
        parsed = parseMachineDiagnostics(
          'ERROR|COMPILE_TIME_ERROR|INVALID_ASSIGNMENT|'
          r'c:\Users\dev\app\lib\src\broken.dart|1|16|3|Bad type.'
          '\r\n',
          Directory(r'C:\Users\dev\app'),
        );
      });

      test(
        'Then paths are stripped case-insensitively and normalized to POSIX slashes',
        () {
          expect(parsed, hasLength(1));
          expect(parsed.single.file, 'lib/src/broken.dart');
          expect(parsed.single.message, 'Bad type.');
        },
      );
    });
  });
}
