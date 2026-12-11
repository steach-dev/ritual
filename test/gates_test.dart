@Tags(['slow'])
library;

import 'dart:io';

import 'package:ritual/src/config/config.dart';
import 'package:ritual/src/gates/analyze_gate.dart';
import 'package:ritual/src/gates/changes.dart';
import 'package:ritual/src/gates/gate.dart';
import 'package:ritual/src/gates/guard_gate.dart';
import 'package:ritual/src/gates/rewrite_gates.dart';
import 'package:ritual/src/toolchain/toolchain.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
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
      _write(
        project(),
        'analysis_options.yaml',
        'include: package:lints/recommended.yaml\n'
            'linter:\n  rules:\n    - deprecated_member_use_from_same_package\n',
      );
      _write(project(), 'lib/src/legacy.dart', _legacy);
      _write(project(), 'lib/src/model.dart', _model);
      _write(project(), 'lib/src/model.g.dart', _generated);
      await _run(project(), 'dart', ['pub', 'get', '--offline']);
      await _run(project(), 'git', ['init', '--quiet']);
      await _run(project(), 'git', ['add', '.']);
      await _run(project(), 'git', [
        '-c', 'user.name=ritual', '-c', 'user.email=ritual@example.com', //
        '-c', 'commit.gpgsign=false', 'commit', '--quiet', '-m', 'base',
      ]);
      baseline = AnalyzerBaseline(await analyzeProject(project(), Toolchain()));
    });

    Future<List<GateResult>> gate(List<Gate> gates, {GuardScope? scope}) async {
      final context = GateContext(
        root: project(),
        config: const RitualConfig(),
        toolchain: Toolchain(),
        changes: await ChangeSet.fromGit(project(), 'HEAD'),
        baseline: baseline,
        scope: scope,
      );
      return runGates(context, gates);
    }

    group('When a generated file is edited without its source', () {
      late GateResult result;
      setUp(() async {
        _write(project(), 'lib/src/model.g.dart', '$_generated// hand edit\n');
        result = (await gate([const GuardGate()])).single;
      });

      test('Then the guard digest equals test/goldens/digest_guard.txt', () {
        expectGolden(result.detail, 'test/goldens/digest_guard.txt');
      });
    });

    group('When a generated file changes together with its source', () {
      late GateResult result;
      setUp(() async {
        _write(
          project(),
          'lib/src/model.dart',
          'class Model {\n  int? id;\n}\n',
        );
        _write(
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
        _write(project(), 'lib/dart_pkg.dart', '// out of scope\n');
        _write(project(), 'lib/src/slugify.dart', '// in scope\n');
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
        _write(project(), 'lib/src/model.g.dart', '$_generated// hand edit\n');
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

    group('When a changed file is badly formatted', () {
      late GateResult result;
      setUp(() async {
        _write(project(), 'lib/src/extra.dart', 'int  answer( )=>42;\n');
        result = (await gate([const FormatGate()])).single;
      });

      test('Then the format gate warns that it formatted the file', () {
        expect(result.detail, 'formatted lib/src/extra.dart');
      });
      test('Then the file is left formatted', () {
        expect(_read(project(), 'lib/src/extra.dart'), 'int answer() => 42;\n');
      });
    });

    group('When a changed file has a fixable lint', () {
      setUp(() async {
        _write(
          project(),
          'lib/src/extra.dart',
          'Object make() => new Object();\n',
        );
        await gate([const FixGate()]);
      });

      test('Then the fix gate rewrites it', () {
        expect(
          _read(project(), 'lib/src/extra.dart'),
          'Object make() => Object();\n',
        );
      });
    });

    group('When the change adds a type error', () {
      late GateResult result;
      setUp(() async {
        _write(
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
        _write(project(), 'lib/src/extra.dart', 'int answer() => 42;\n');
        result = (await gate([const AnalyzeGate()])).single;
      });

      test('Then the analyze gate passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When a new line calls the deprecated member', () {
      late List<String> keys;
      setUp(() async {
        _write(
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
  });
}

void _write(Directory root, String path, String content) {
  final file = File('${root.path}/$path');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(content);
}

String _read(Directory root, String path) =>
    File('${root.path}/$path').readAsStringSync();

Future<void> _run(Directory root, String tool, List<String> arguments) async {
  final result = await Process.run(
    tool,
    arguments,
    workingDirectory: root.path,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      tool,
      arguments,
      '${result.stderr}',
      result.exitCode,
    );
  }
}
