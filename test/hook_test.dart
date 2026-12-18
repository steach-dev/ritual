import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/hook.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

typedef _Run = ({int? exitCode, String output, String errors});

/// The stdin each agent's hook gets, as far as Ritual reads it.
enum _Agent {
  claude,
  antigravity,
  cursor;

  String input(Directory project, {required bool retried}) =>
      jsonEncode(switch (this) {
        claude => {
          'session_id': 'one',
          'cwd': project.path,
          'stop_hook_active': retried,
        },
        antigravity => {
          'conversationId': 'one',
          'cwd': project.path,
          'continuationActive': retried,
        },
        cursor => {
          'conversation_id': 'one',
          'workspace_roots': [project.path],
          'loop_count': retried ? 1 : 0,
        },
      });
}

Future<_Run> _hook(
  String event,
  Directory project,
  Directory sessions, {
  bool retried = false,
  _Agent agent = _Agent.claude,
}) async {
  final output = StringBuffer();
  final errors = StringBuffer();
  final input = agent.input(project, retried: retried);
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

  group('Given an Antigravity session that committed a type error', () {
    final project = tempDirPerTest('ritual_hook_');
    final sessions = tempDirPerTest('ritual_sessions_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      writeFile(project(), '.gitignore', '.dart_tool/\n.ritual/\n');
      writeFile(project(), 'ritual.yaml', 'version: 1\n');
      await resolveAndCommit(project());
      await _hook(
        'session-start',
        project(),
        sessions(),
        agent: _Agent.antigravity,
      );
      writeFile(project(), 'lib/broken.dart', "int broken() => 'no';\n");
      await commitAll(project());
    });

    group('When the agent tries to stop', () {
      late _Run run;
      setUp(
        () async => run = await _hook(
          'stop',
          project(),
          sessions(),
          agent: _Agent.antigravity,
        ),
      );

      test('Then it is told to continue with the failed gate', () {
        expect(
          jsonDecode(run.output),
          allOf(
            containsPair('decision', 'continue'),
            containsPair('reason', contains('GATE analyze FAILED')),
          ),
        );
      });
    });
  });

  group('Given a Cursor session that committed a type error', () {
    final project = tempDirPerTest('ritual_hook_');
    final sessions = tempDirPerTest('ritual_sessions_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      writeFile(project(), '.gitignore', '.dart_tool/\n.ritual/\n');
      writeFile(project(), 'ritual.yaml', 'version: 1\n');
      await resolveAndCommit(project());
      await _hook('session-start', project(), sessions(), agent: _Agent.cursor);
      writeFile(project(), 'lib/broken.dart', "int broken() => 'no';\n");
      await commitAll(project());
    });

    group('When the agent tries to stop', () {
      late _Run run;
      setUp(
        () async => run = await _hook(
          'stop',
          project(),
          sessions(),
          agent: _Agent.cursor,
        ),
      );

      test('Then the failed gate is its follow-up message', () {
        expect(
          jsonDecode(run.output),
          containsPair('followup_message', contains('GATE analyze FAILED')),
        );
      });
    });

    group('When it stops again after the follow-up', () {
      late _Run run;
      setUp(
        () async => run = await _hook(
          'stop',
          project(),
          sessions(),
          retried: true,
          agent: _Agent.cursor,
        ),
      );

      test('Then no follow-up is sent', () => expect(run.output, isEmpty));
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
