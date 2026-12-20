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

  String input(
    Directory project, {
    required bool retried,
    String? terminationReason,
    String? status,
  }) => jsonEncode(switch (this) {
    claude => {
      'session_id': 'one',
      'cwd': project.path,
      'stop_hook_active': retried,
    },
    antigravity => {
      'conversationId': 'one',
      'cwd': project.path,
      'continuationActive': retried,
      'terminationReason': ?terminationReason,
    },
    cursor => {
      'conversation_id': 'one',
      'workspace_roots': [project.path],
      'loop_count': retried ? 1 : 0,
      'status': ?status,
    },
  });
}

Future<_Run> _hook(
  String event,
  Directory project,
  Directory sessions, {
  bool retried = false,
  _Agent agent = _Agent.claude,
  String? terminationReason,
  String? status,
}) async {
  final output = StringBuffer();
  final errors = StringBuffer();
  final input = agent.input(
    project,
    retried: retried,
    terminationReason: terminationReason,
    status: status,
  );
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

  group('Given a Ritual project with pre-existing dirty broken Dart WIP', () {
    final project = tempDirPerTest('ritual_hook_dirty_');
    final sessions = tempDirPerTest('ritual_sessions_dirty_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      writeFile(project(), '.gitignore', '.dart_tool/\n.ritual/\n');
      writeFile(project(), 'ritual.yaml', 'version: 1\n');
      await resolveAndCommit(project());
      writeFile(project(), 'lib/wip.dart', "int broken() => 'no';\n");
      await _hook('session-start', project(), sessions());
    });

    group('When the agent stops after a read-only turn (no new edits)', () {
      late _Run run;
      setUp(() async => run = await _hook('stop', project(), sessions()));

      test('Then the stop hook skips verification cleanly', () {
        expect((run.exitCode, run.output, run.errors), (0, '', ''));
      });
    });
  });

  group(
    'Given an Antigravity session cancelled by the user after broken code',
    () {
      final project = tempDirPerTest('ritual_hook_cancel_');
      final sessions = tempDirPerTest('ritual_sessions_cancel_');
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
      });

      group('When the stop hook receives terminationReason USER_CANCELED', () {
        late _Run run;
        setUp(
          () async => run = await _hook(
            'stop',
            project(),
            sessions(),
            agent: _Agent.antigravity,
            terminationReason: 'USER_CANCELED',
          ),
        );

        test('Then it does not force the agent to continue', () {
          expect((run.exitCode, run.output, run.errors), (0, '', ''));
        });
      });
    },
  );

  group('Given a Ritual Flutter project with layers and custom rules', () {
    final project = tempDirPerTest('ritual_hook_brief_');
    final sessions = tempDirPerTest('ritual_sessions_brief_');
    setUp(() async {
      copyFixture('flutter_riverpod_app', project());
      writeFile(project(), '.gitignore', '.dart_tool/\n.ritual/\n');
      writeFile(project(), 'ritual.yaml', '''
version: 1
layers:
  - name: presentation
    paths: ["lib/features/*/presentation/**"]
    may_import: [domain, core]
  - name: domain
    paths: ["lib/features/*/domain/**"]
    may_import: [core]
  - name: core
    paths: ["lib/core/**"]
rules:
  - id: no-print
    paths: ["lib/**"]
    forbid_call: ["print"]
    message: "Use AppLogger instead of print()."
''');
      await commitAll(project());
    });

    group('When session-start runs for Claude Code', () {
      late _Run run;
      setUp(
        () async => run = await _hook('session-start', project(), sessions()),
      );

      test(
        'Then it injects project layers, custom rules, and matching skills',
        () {
          final decoded = jsonDecode(run.output) as Map<String, Object?>;
          final specific =
              decoded['hookSpecificOutput']! as Map<String, Object?>;
          final context = specific['additionalContext']! as String;
          expect(context, contains('enforce: standard'));
          expect(context, contains('Layer `presentation`'));
          expect(context, contains('Rule `no-print`'));
          expect(context, contains('G8 responsive/a11y widget sweep'));
          expect(context, contains('riverpod-3'));
        },
      );
    });
  });
}
