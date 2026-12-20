@Tags(['slow'])
library;

import 'dart:convert';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/verify.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

const _contract = '''
id: tidy
kind: fix
goal: Keep the package tidy.
acceptance:
  - id: A1
    text: Slugs stay lowercase.
    verify: unit_test
scope:
  allow: ["lib/**"]
gates: [guard, format]
''';

const _probeContract = '''
id: smoke
kind: fix
goal: The smoke command succeeds.
acceptance:
  - id: A1
    text: The smoke command exits 0.
    verify: probe
scope:
  allow: ["lib/**"]
probes:
  - {run: "exit 3", criterion: A1, exit: 0}
gates: [probes]
''';

typedef _Run = ({int exitCode, String out});

Future<_Run> _verify(String root, [List<String> extra = const []]) async {
  final out = StringBuffer();
  final exitCode =
      await (CommandRunner<int>('ritual', '')
            ..addCommand(VerifyCommand(out: out, err: out)))
          .run(['verify', '--project', root, ...extra]);
  return (exitCode: exitCode ?? 0, out: out.toString());
}

void main() {
  group('Given a resolved, committed copy of the Dart package fixture', () {
    final project = tempDirPerTest('ritual_verify_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      await resolveAndCommit(project());
    });

    group('When verify runs on a change that adds an analyzer error', () {
      late _Run run;
      setUp(() async {
        writeFile(project(), 'lib/src/broken.dart', 'int broken() => "x";\n');
        run = await _verify(project().path);
      });

      test('Then it exits 1', () {
        expect(run.exitCode, 1, reason: run.out);
      });

      test('Then the table shows the analyze gate failed', () {
        expect(run.out, contains('G4  analyze  fail'));
      });
    });

    group(
      'When verify --json runs on a change that adds an analyzer error',
      () {
        late Map<String, Object?> json;
        setUp(() async {
          writeFile(project(), 'lib/src/broken.dart', 'int broken() => "x";\n');
          json =
              jsonDecode((await _verify(project().path, ['--json'])).out)
                  as Map<String, Object?>;
        });

        test('Then it reports the change as blocked', () {
          expect(json['blocked'], isTrue);
        });

        test('Then the analyze gate is listed as failed', () {
          expect(
            json['gates'],
            contains(
              allOf(
                containsPair('gate', 'analyze'),
                containsPair('verdict', 'fail'),
              ),
            ),
            reason: '$json',
          );
        });
      },
    );

    group('When verify runs on a clean change', () {
      late _Run run;
      setUp(() async {
        writeFile(
          project(),
          'lib/src/shout.dart',
          'String shout(String text) => text.toUpperCase();\n',
        );
        run = await _verify(project().path);
      });

      test('Then it exits 0', () {
        expect(run.exitCode, 0, reason: run.out);
      });

      test('Then the scorecard summarizes passed gates and warnings', () {
        expect(run.out, contains('Ready for review ('));
      });
    });

    group(
      'When verify runs for a task whose contract lists only two gates',
      () {
        late _Run run;
        setUp(() async {
          writeFile(project(), '.ritual/tasks/tidy/contract.yaml', _contract);
          run = await _verify(project().path, ['--task', 'tidy']);
        });

        test("Then it exits 0: Ritual's own files are outside the change", () {
          expect(run.exitCode, 0, reason: run.out);
        });

        test('Then the table holds only those gates', () {
          expect(
            [
              for (final line
                  in run.out.split('\n').takeWhile((line) => line.isNotEmpty))
                line.substring(0, 13).trim(),
            ],
            ['G0  guard', 'G2  format'],
          );
        });
      },
    );

    group('When verify --affected runs on a clean change', () {
      late _Run run;
      setUp(() async {
        writeFile(
          project(),
          'lib/src/shout.dart',
          'String shout(String text) => text.toUpperCase();\n',
        );
        run = await _verify(project().path, ['--affected']);
      });

      test('Then it exits 0', () {
        expect(run.exitCode, 0, reason: run.out);
      });

      test('Then G3 fix is skipped in affected mode', () {
        expect(
          run.out,
          contains('G3  fix      skip (skipped in --affected mode)'),
        );
      });

      test('Then G6 tests is skipped when no tests cover the new file', () {
        expect(run.out, contains('G6  tests    skip (no affected tests)'));
      });
    });

    group('When verify runs for a task whose probe exits non-zero', () {
      late _Run run;
      setUp(() async {
        writeFile(
          project(),
          '.ritual/tasks/smoke/contract.yaml',
          _probeContract,
        );
        run = await _verify(project().path, ['--task', 'smoke']);
      });

      test('Then the probes gate fails in the table', () {
        expect(run.out, contains('G9  probes   fail'));
      });
    });

    group(
      'When verify runs with --markdown and --github-annotations on a broken file',
      () {
        late _Run run;
        setUp(() async {
          writeFile(project(), 'lib/src/broken.dart', 'int broken() => "x";\n');
          run = await _verify(project().path, [
            '--markdown',
            '--github-annotations',
          ]);
        });

        test(
          'Then it emits a Markdown gate table and GitHub ::error annotation',
          () {
            expect(run.exitCode, 1);
            expect(run.out, contains('### Ritual Verify — BLOCKED'));
            expect(run.out, contains('| `G4` `analyze` | **fail** |'));
            expect(
              run.out,
              contains(
                '::error file=lib/src/broken.dart,line=1,title=Ritual G4 (analyze)::',
              ),
            );
          },
        );
      },
    );

    group('When verify --fail-on-warn runs on an unformatted file', () {
      late _Run run;
      setUp(() async {
        writeFile(project(), 'lib/src/messy.dart', 'int   messy( )=>1;\n');
        run = await _verify(project().path, ['--affected', '--fail-on-warn']);
      });

      test('Then it exits 1 even though no gate failed', () {
        expect(run.exitCode, 1, reason: run.out);
        expect(run.out, contains('G2  format   warn'));
      });
    });
  });

  group(
    'Given a Flutter project with an embedded workspace package app_ui',
    () {
      final project = tempDirPerTest('ritual_verify_pkg_');
      setUp(() async {
        copyFixture('flutter_design_system_app', project());
        await resolveAndCommit(project(), tool: 'flutter');
        await runOrThrow(project(), 'flutter', ['pub', 'get', '--offline']);
      });

      group('When verify --package unknown_pkg runs', () {
        late _Run run;
        setUp(
          () async =>
              run = await _verify(project().path, ['--package', 'unknown_pkg']),
        );

        test('Then it exits 66 and lists available workspace packages', () {
          expect(run.exitCode, 66);
          expect(run.out, contains('app_ui'));
        });
      });
    },
  );
}
