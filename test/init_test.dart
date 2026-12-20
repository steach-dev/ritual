import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/init.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

void main() {
  for (final name in fixtureNames) {
    group('Given a copy of the $name fixture', () {
      final project = _givenFixtureCopy(name);
      group('When init runs with every default answer', () {
        _whenInitRuns(project, const []);

        test('Then ritual.yaml equals test/goldens/init_$name.yaml', () {
          expectGolden(_config(project), 'test/goldens/init_$name.yaml');
        });
      });
    });
  }

  group(
    'Given a copy of the riverpod fixture, whose screen imports its data layer',
    () {
      final project = _givenFixtureCopy('flutter_riverpod_app');

      group('When init runs', () {
        final run = _whenInitRuns(project, const []);

        test('Then the existing presentation → data import is reported', () {
          expect(
            run().output,
            contains(
              'presentation → data: lib/features/profile/presentation/profile_screen.dart',
            ),
          );
        });
      });

      group('When init runs and the layer rules are declined', () {
        _whenInitRuns(project, ['n']);

        test('Then ritual.yaml has no layers', () {
          expect(_config(project), contains('layers: []'));
        });
      });
    },
  );

  group(
    'Given an initialised project whose ritual.yaml was edited by hand',
    () {
      final project = _givenFixtureCopy('dart_pkg');
      late String edited;
      setUp(() async {
        await _init(project(), const []);
        edited = _config(
          project,
        ).replaceFirst('repair_rounds: 4', 'repair_rounds: 9');
        File('${project().path}/ritual.yaml').writeAsStringSync(edited);
      });

      group('When init reruns and replacing is not confirmed', () {
        final run = _whenInitRuns(project, const []);

        test('Then the diff names the changed field', () {
          expect(run().output, contains('budgets.repair_rounds: 9 → 4'));
        });
        test('Then ritual.yaml keeps the hand edit', () {
          expect(_config(project), edited);
        });
      });

      group('When init reruns and replacing is confirmed', () {
        _whenInitRuns(project, ['', 'y']);

        test('Then ritual.yaml is replaced by the proposal', () {
          expect(_config(project), contains('repair_rounds: 4'));
        });
      });
    },
  );

  group('Given an initialised project', () {
    final project = _givenFixtureCopy('dart_cli');
    setUp(() async => _init(project(), const []));

    group('When init runs again', () {
      _whenInitRuns(project, const []);

      test('Then .gitignore lists the runtime paths only once', () {
        expect('.ritual/index.json'.allMatches(_gitignore(project)).length, 1);
      });
    });
  });

  group('Given a .gitignore that already ignores .ritual/', () {
    final project = _givenFixtureCopy('dart_pkg');
    setUp(
      () =>
          File('${project().path}/.gitignore').writeAsStringSync('.ritual/\n'),
    );

    group('When init runs', () {
      _whenInitRuns(project, const []);

      test('Then .gitignore is left as it was', () {
        expect(_gitignore(project), '.ritual/\n');
      });
    });
  });

  group(
    'Given a project depending on both flutter_riverpod and flutter_bloc',
    () {
      final project = _givenProject(
        'name: app\ndependencies:\n  flutter_riverpod: ^3.0.0\n  flutter_bloc: ^9.0.0\n',
      );

      group('When init runs and bloc is chosen after an unknown answer', () {
        _whenInitRuns(project, ['', 'redux', 'bloc']);

        test('Then ritual.yaml settles the state framework as bloc', () {
          expect(_config(project), contains('frameworks:\n  state: "bloc"'));
        });
      });
    },
  );

  group('Given a Flutter app that only has android and ios folders', () {
    final project = _givenProject(
      'name: app\ndependencies:\n  flutter:\n    sdk: flutter\n',
      files: ['lib/main.dart', 'android/build.gradle', 'ios/Podfile'],
    );

    group('When init runs', () {
      _whenInitRuns(project, const []);

      test('Then the desktop sweep surface is left out', () {
        expect(_config(project), isNot(contains('width: 1280')));
      });
    });
  });

  group('Given a project with an AGENTS.md', () {
    final project = _givenProject('name: app\n', files: ['AGENTS.md']);

    group('When init runs and the Ritual section is accepted', () {
      _whenInitRuns(project, ['', 'y']);

      test('Then the section tells agents to verify before reporting done', () {
        expect(
          File('${project().path}/AGENTS.md').readAsStringSync(),
          contains('`ritual_verify`'),
        );
      });

      test('Then AGENTS.md gains the Ritual section', () {
        expect(_agentsMd(project), contains('## Ritual'));
      });
    });

    group('When init runs twice, accepting every question', () {
      setUp(() async => _init(project(), ['', 'y']));
      _whenInitRuns(project, ['', 'y', 'y']);

      test('Then the Ritual section appears once', () {
        expect('## Ritual'.allMatches(_agentsMd(project)).length, 1);
      });
    });
  });

  group('Given a project without agent files set up for Ritual', () {
    final project = _givenProject('name: app\n');

    group('When init runs with every default', () {
      _whenInitRuns(project, []);

      test('Then no agent files are created until an agent is chosen', () {
        expect(File('${project().path}/.mcp.json').existsSync(), isFalse);
      });
    });

    group('When init runs with --yes and --agent antigravity', () {
      late _InitRun run;
      setUp(() async {
        run = await _init(
          project(),
          const [],
          extraArgs: ['--yes', '--agent', 'antigravity'],
        );
      });

      test('Then it exits 0 without prompting and installs the plugin', () {
        expect(run.exitCode, 0);
        expect(
          File(
            '${project().path}/.agents/plugins/ritual/plugin.json',
          ).existsSync(),
          isTrue,
        );
      });
    });

    group('When init runs and claude is chosen interactively', () {
      _whenInitRuns(project, ['', 'claude']);

      test('Then .mcp.json registers the ritual MCP server', () {
        expect(
          File('${project().path}/.mcp.json').readAsStringSync(),
          contains('"ritual"'),
        );
      });
    });
  });

  group('Given a minimal Dart Frog project', () {
    final project = tempDirPerTest('ritual_init_frog_');
    setUp(() => writeDartFrogProject(project()));

    group('When init runs with every default answer', () {
      _whenInitRuns(project, const []);

      test("Then Dart Frog's generated folder is protected", () {
        expect(_config(project), contains('- ".dart_frog/**"'));
      });
    });
  });

  group('Given a FlutterFlow export', () {
    final project = _givenProject(
      'name: app\ndependencies:\n  flutter:\n    sdk: flutter\n',
      files: ['lib/main.dart', 'lib/flutter_flow/flutter_flow_theme.dart'],
    );

    group('When init runs', () {
      _whenInitRuns(project, const []);

      test('Then FlutterFlow-owned code is protected like generated code', () {
        expect(_config(project), contains('"lib/flutter_flow/**"'));
      });
    });
  });

  group('Given a Flutter app with a standalone app_theme.dart file', () {
    final project = _givenProject(
      'name: app\ndependencies:\n  flutter:\n    sdk: flutter\n',
      files: ['lib/main.dart', 'lib/app_theme.dart'],
    );

    group('When init runs', () {
      _whenInitRuns(project, const []);

      test('Then ui.theme_files automatically includes lib/app_theme.dart', () {
        expect(_config(project), contains('- "lib/app_theme.dart"'));
      });
    });
  });
}

typedef _InitRun = ({int exitCode, String output});

Future<_InitRun> _init(
  Directory root,
  List<String> answers, {
  List<String> extraArgs = const [],
}) async {
  final out = StringBuffer();
  final pending = [...answers];
  final runner = CommandRunner<int>('ritual', 'test')
    ..addCommand(
      InitCommand(
        out: out,
        err: out,
        readLine: () => pending.isEmpty ? null : pending.removeAt(0),
      ),
    );
  final exitCode = await runner.run(['init', ...extraArgs, root.path]) ?? -1;
  return (exitCode: exitCode, output: out.toString());
}

/// When-step: runs `ritual init` with scripted [answers] (end of input takes defaults).
_InitRun Function() _whenInitRuns(
  Directory Function() project,
  List<String> answers,
) {
  late _InitRun run;
  setUp(() async => run = await _init(project(), answers));
  return () => run;
}

Directory Function() _givenFixtureCopy(String name) {
  final dir = tempDirPerTest('ritual_init_');
  setUp(() => copyFixture(name, dir()));
  return dir;
}

Directory Function() _givenProject(
  String pubspec, {
  List<String> files = const [],
}) {
  final dir = tempDirPerTest('ritual_init_');
  setUp(() {
    File('${dir().path}/pubspec.yaml').writeAsStringSync(pubspec);
    for (final path in files) {
      File('${dir().path}/$path').createSync(recursive: true);
    }
  });
  return dir;
}

String _config(Directory Function() project) =>
    File('${project().path}/ritual.yaml').readAsStringSync();

String _agentsMd(Directory Function() project) =>
    File('${project().path}/AGENTS.md').readAsStringSync();

String _gitignore(Directory Function() project) =>
    File('${project().path}/.gitignore').readAsStringSync();
