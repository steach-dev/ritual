import 'dart:convert';
import 'dart:io';

import 'package:ritual_cli/src/runner/claude_code_runner.dart';
import 'package:ritual_cli/src/runner/fake_runner.dart';
import 'package:ritual_cli/src/runner/plan.dart';
import 'package:ritual_cli/src/runner/review.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:test/test.dart';

import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

const _plan = {
  'steps': ['Add the avatar picker'],
  'files_to_change': ['lib/profile_screen.dart'],
  'files_to_create': <String>[],
  'reuse': [
    {'symbol': 'ProfileRepository', 'file': 'lib/profile_repository.dart'},
  ],
  'tests': [
    {'criterion': 'A1', 'file': 'test/profile_test.dart', 'name': 'A1: picker'},
  ],
  'risks': <String>[],
};

/// What `claude -p --output-format json` printed in spike S3, trimmed.
final _success = jsonEncode({
  'type': 'result',
  'subtype': 'success',
  'is_error': false,
  'result': 'Planned.',
  'structured_output': _plan,
  'total_cost_usd': 0.056,
  'num_turns': 7,
  'usage': {'input_tokens': 0},
  'modelUsage': {
    'claude-sonnet-5-5': {
      'inputTokens': 1200,
      'outputTokens': 900,
      'cacheReadInputTokens': 80000,
      'cacheCreationInputTokens': 3000,
    },
    'claude-haiku-5-5': {'inputTokens': 300, 'outputTokens': 20},
  },
  'permission_denials': [
    {
      'tool_name': 'Edit',
      'tool_use_id': 'x',
      'tool_input': <String, Object?>{},
    },
  ],
});

/// What a budget cap tripping mid-stage prints (observed with Claude Code 2.1.319).
final _budgetTrip = jsonEncode({
  'type': 'result',
  'subtype': 'error_max_budget_usd',
  'is_error': true,
  'terminal_reason': 'budget_exhausted',
  'errors': [r'Reached maximum budget ($0.0001)'],
  'total_cost_usd': 0.0001268,
  'num_turns': 1,
  'modelUsage': {
    'claude-haiku-5-5': {'inputTokens': 1173, 'outputTokens': 19},
  },
});

/// What claude prints when the account's usage limit is reached: a "success" flagged is_error.
final _usageLimit = jsonEncode({
  'type': 'result',
  'subtype': 'success',
  'is_error': true,
  'result': "You've hit your 5-hour limit · resets 12pm",
  'total_cost_usd': 0,
  'num_turns': 1,
});

/// A stand-in `claude` that records its arguments and stdin, then prints [stdout] to stdout,
/// [stderr] to stderr, and exits with [exitCode].
File _fakeClaude(
  Directory dir, {
  String stdout = '',
  String stderr = '',
  int exitCode = 0,
}) {
  File('${dir.path}/stdout.txt').writeAsStringSync(stdout);
  File('${dir.path}/stderr.txt').writeAsStringSync(stderr);
  final script = File('${dir.path}/claude')
    ..writeAsStringSync('''
#!/bin/sh
printf '%s\\n' "\$@" > "${dir.path}/args.txt"
cat > "${dir.path}/stdin.txt"
cat "${dir.path}/stdout.txt"
cat "${dir.path}/stderr.txt" >&2
exit $exitCode
''');
  Process.runSync('chmod', ['+x', script.path]);
  return script;
}

StageRequest _planRequest(Directory dir) => StageRequest(
  stage: Stage.plan,
  prompt: 'Plan the avatar picker.',
  role: 'You are the planner.',
  workingDirectory: dir,
  budgetUsd: 0.5,
  outputSchema: const {'type': 'object'},
  mcpServers: const [
    McpServer('ritual', 'ritual', ['mcp']),
  ],
);

String _read(Directory dir, String name) =>
    File('${dir.path}/$name').readAsStringSync();

void main() {
  group('Given a claude that exits without reading its prompt', () {
    final dir = tempDirPerTest('ritual_runner_');
    late String claude;
    setUp(() async {
      claude = '${dir().path}/claude';
      File(claude).writeAsStringSync('#!/bin/sh\nexit 1\n');
      await Process.run('chmod', ['+x', claude]);
    });

    group('When a prompt larger than the pipe buffer is sent', () {
      late StageResult result;
      setUp(() async {
        result = await ClaudeCodeRunner(executable: claude).run(
          StageRequest(
            stage: Stage.plan,
            prompt: 'x' * (4 << 20),
            role: 'You are the planner.',
            workingDirectory: dir(),
            budgetUsd: 0.5,
          ),
        );
      });

      test('Then the stage is reported as failed', () {
        expect(result.outcome, StageOutcome.failed);
      });
    });
  });

  group('Given a claude that answers a plan stage successfully', () {
    final dir = tempDirPerTest('ritual_runner_');
    late StageResult result;
    setUp(() async {
      final claude = _fakeClaude(dir(), stdout: _success);
      result = await ClaudeCodeRunner(executable: claude.path)
          .run(_planRequest(dir()));
    });

    group('When the stage runs', () {
      test('Then the structured output is the answer', () {
        expect(result.output, _plan);
      });

      test('Then usage is summed over every model it used', () {
        expect(result.usage.toJson(), {
          'input_tokens': 1500,
          'output_tokens': 920,
          'cache_read_tokens': 80000,
          'cache_creation_tokens': 3000,
          'cost_usd': 0.056,
          'turns': 7,
        });
      });

      test('Then refused tools are reported', () {
        expect(result.permissionDenials, ['Edit']);
      });

      test('Then the prompt went in on stdin', () {
        expect(_read(dir(), 'stdin.txt'), 'Plan the avatar picker.');
      });

      test('Then the arguments equal test/goldens/claude_args_plan.txt', () {
        expectGolden(
          _read(dir(), 'args.txt'),
          'test/goldens/claude_args_plan.txt',
        );
      });
    });
  });

  group('Given an implement-stage request', () {
    group('When its claude arguments are built', () {
      late List<String> arguments;
      setUp(
        () => arguments = claudeArguments(
          StageRequest(
            stage: Stage.implement,
            prompt: '',
            role: 'You are the implementer.',
            workingDirectory: Directory.systemTemp,
            budgetUsd: 2,
          ),
        ),
      );

      test('Then they equal test/goldens/claude_args_implement.txt', () {
        expectGolden(
          '${arguments.join('\n')}\n',
          'test/goldens/claude_args_implement.txt',
        );
      });
    });
  });

  group('Given a claude whose budget cap trips mid-stage', () {
    final dir = tempDirPerTest('ritual_runner_budget_');
    late StageResult result;
    setUp(() async {
      final claude = _fakeClaude(dir(), stdout: _budgetTrip);
      result = await ClaudeCodeRunner(executable: claude.path)
          .run(_planRequest(dir()));
    });

    group('When the stage runs', () {
      test('Then the outcome is budget_exceeded with the reason', () {
        expect(
          (result.outcome, result.error),
          (StageOutcome.budgetExceeded, r'Reached maximum budget ($0.0001)'),
        );
      });

      test('Then the tokens spent before the cap are still recorded', () {
        expect(result.usage.inputTokens, 1173);
      });
    });
  });

  group('Given a claude whose account hit its usage limit', () {
    final dir = tempDirPerTest('ritual_runner_limit_');
    late StageResult result;
    setUp(() async {
      final claude = _fakeClaude(dir(), stdout: _usageLimit);
      result = await ClaudeCodeRunner(executable: claude.path)
          .run(_planRequest(dir()));
    });

    group('When the stage runs', () {
      test('Then it failed with the limit message as the reason', () {
        expect(
          (result.outcome, result.error),
          (StageOutcome.failed, "You've hit your 5-hour limit · resets 12pm"),
        );
      });
    });
  });

  group('Given a claude that crashes without a result', () {
    final dir = tempDirPerTest('ritual_runner_crash_');
    late StageResult result;
    setUp(() async {
      final claude = _fakeClaude(dir(), stderr: 'boom', exitCode: 1);
      result = await ClaudeCodeRunner(executable: claude.path)
          .run(_planRequest(dir()));
    });

    group('When the stage runs', () {
      test('Then it failed with stderr as the reason', () {
        expect(
          (result.outcome, result.error),
          (StageOutcome.failed, 'no result from the agent (exit 1): boom'),
        );
      });
    });
  });

  group('Given no claude executable', () {
    final dir = tempDirPerTest('ritual_runner_missing_');
    late StageResult result;
    setUp(
      () async => result = await const ClaudeCodeRunner(
        executable: 'ritual-no-such-claude',
      ).run(_planRequest(dir())),
    );

    group('When a stage runs', () {
      test('Then it failed naming the executable', () {
        expect(
          result.error,
          startsWith('could not start ritual-no-such-claude'),
        );
      });
    });
  });

  group('Given a FakeRunner scripted to write one file and delete another', () {
    final dir = tempDirPerTest('ritual_fake_runner_');
    late FakeRunner runner;
    setUp(() {
      File('${dir().path}/lib/old.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('// old');
      runner = FakeRunner([
        const FakeStep(edits: {'lib/new.dart': '// new', 'lib/old.dart': null}),
      ]);
    });

    StageRequest implement() => StageRequest(
      stage: Stage.implement,
      prompt: '',
      role: '',
      workingDirectory: dir(),
      budgetUsd: 1,
    );

    group('When its step runs', () {
      setUp(() async => runner.run(implement()));

      test('Then the working directory holds exactly the scripted files', () {
        expect(
          [
            for (final file in Directory(
              '${dir().path}/lib',
            ).listSync().whereType<File>())
              file.uri.pathSegments.last,
          ],
          ['new.dart'],
        );
      });
    });

    group('When a second stage runs past the end of the script', () {
      late Future<StageResult> second;
      setUp(() async {
        await runner.run(implement());
        second = runner.run(implement());
      });

      test('Then it throws instead of passing silently', () {
        expect(second, throwsStateError);
      });
    });
  });

  group('Given planner answers', () {
    group('When a complete plan is parsed', () {
      late List<String> errors;
      setUp(() => errors = parsePlan(_plan).errors);

      test('Then it has no errors', () {
        expect(errors, isEmpty);
      });
    });

    group('When a plan lacks tests and has a malformed reuse entry', () {
      late List<String> errors;
      setUp(
        () => errors = parsePlan(
          {
            ..._plan,
            'reuse': [
              {'symbol': 'ProfileRepository'},
            ],
          }..remove('tests'),
        ).errors,
      );

      test('Then each problem is reported at its path', () {
        expect(errors, [
          'tests: missing',
          'reuse[0]: needs string fields symbol, file',
        ]);
      });
    });
  });

  group('Given reviewer answers', () {
    group('When findings with a criterion and a general note are parsed', () {
      late List<FindingSeverity>? severities;
      setUp(() {
        final finding = {
          'criterion': 'A1',
          'severity': 'blocking',
          'file': 'lib/a.dart',
          'line': 3,
          'text': 'Empty input is not handled.',
        };
        severities = parseFindings({
          'findings': [
            finding,
            {...finding, 'criterion': null, 'severity': 'note'},
          ],
        }).findings?.map((finding) => finding.severity).toList();
      });

      test('Then both are read with their severities', () {
        expect(severities, [FindingSeverity.blocking, FindingSeverity.note]);
      });
    });

    group('When a finding has an unknown severity and a string line', () {
      late ({List<Finding>? findings, List<String> errors}) parsed;
      setUp(
        () => parsed = parseFindings({
          'findings': [
            {
              'criterion': 'A1',
              'severity': 'major',
              'file': 'lib/a.dart',
              'line': '3',
              'text': 'x',
            },
          ],
        }),
      );

      test('Then the findings are rejected with each problem at its path', () {
        expect(
          [parsed.findings, ...parsed.errors],
          [
            null,
            'findings[0]: severity must be one of blocking, note',
            'findings[0]: line must be an integer',
          ],
        );
      });
    });
  });
}
