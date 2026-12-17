import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/hook.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

typedef _Run = ({int? exitCode, String output, String errors});

Future<_Run> _hook(
  String event,
  Directory project,
  Directory sessions, {
  bool retried = false,
}) async {
  final output = StringBuffer();
  final errors = StringBuffer();
  final input = jsonEncode({
    'session_id': 'one',
    'cwd': project.path,
    'stop_hook_active': retried,
  });
  final exitCode =
      await (CommandRunner<int>('ritual', '')..addCommand(
            HookCommand(
              out: output,
              err: errors,
              readInput: () async => input,
              sessions: sessions,
            ),
          ))
          .run(['hook', event]);
  return (exitCode: exitCode, output: '$output', errors: '$errors');
}

void main() {
  group('Given a session in a Ritual project that committed a type error', () {
    final project = tempDirPerTest('ritual_hook_');
    final sessions = tempDirPerTest('ritual_sessions_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      writeFile(project(), '.gitignore', '.dart_tool/\n.ritual/\n');
      writeFile(project(), 'ritual.yaml', 'version: 1\n');
      await resolveAndCommit(project());
      await _hook('session-start', project(), sessions());
      writeFile(project(), 'lib/broken.dart', "int broken() => 'no';\n");
      await commitAll(project());
    });

    group('When Claude tries to stop', () {
      late _Run run;
      setUp(() async => run = await _hook('stop', project(), sessions()));

      test('Then it is refused', () {
        expect(run.exitCode, 2, reason: run.output);
      });
      test('Then Claude is told which gate failed', () {
        expect(run.errors, contains('GATE analyze FAILED'));
      });
    });

    group('When it tries to stop again after a repair', () {
      late _Run run;
      setUp(
        () async =>
            run = await _hook('stop', project(), sessions(), retried: true),
      );

      test('Then it may stop', () => expect(run.exitCode, 0));
      test('Then the user is told it is still blocked', () {
        expect(run.output, contains('still blocked'));
      });
    });
  });

  group('Given a project without ritual.yaml', () {
    final project = tempDirPerTest('ritual_hook_');
    final sessions = tempDirPerTest('ritual_sessions_');

    group('When Claude tries to stop', () {
      late _Run run;
      setUp(() async => run = await _hook('stop', project(), sessions()));

      test('Then nothing is checked', () {
        expect((run.exitCode, run.output, run.errors), (0, '', ''));
      });
    });
  });
}
