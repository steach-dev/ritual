@TestOn('!windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:ritual_cli/src/runner/antigravity_runner.dart';
import 'package:ritual_cli/src/runner/claude_code_runner.dart';
import 'package:ritual_cli/src/runner/codex_runner.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:test/test.dart';

import 'helpers/fake_agent.dart';
import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

const _findings = {'findings': <Object?>[]};

StageRequest _request(
  Directory dir,
  Stage stage, {
  Map<String, Object?>? schema,
  Duration? timeLimit,
}) => StageRequest(
  stage: stage,
  prompt: 'Review the change.',
  role: 'You are the reviewer.',
  workingDirectory: dir,
  budgetUsd: 1,
  timeLimit: timeLimit,
  outputSchema: schema,
  mcpServers: const [
    McpServer('ritual', 'ritual', ['mcp']),
  ],
);

/// What `codex exec --json` prints for one turn that answers [message].
String _codexEvents(String message) => [
  {'type': 'thread.started', 'thread_id': 't1'},
  {'type': 'turn.started'},
  {
    'type': 'item.completed',
    'item': {'id': 'item_1', 'type': 'reasoning', 'text': 'Looking.'},
  },
  {
    'type': 'item.completed',
    'item': {'id': 'item_2', 'type': 'agent_message', 'text': message},
  },
  {
    'type': 'turn.completed',
    'usage': {
      'input_tokens': 5000,
      'cached_input_tokens': 4000,
      'output_tokens': 300,
    },
  },
].map(jsonEncode).join('\n');

/// What `agy -p --output-format json` printed when the account's quota ran out (agy 1.5.32).
const _agyQuota =
    '{"conversation_id":"c1","status":"ERROR","response":"",'
    '"error":"Individual quota reached. Please upgrade your subscription to increase '
    'your limits. Resets in 11h5m47s.","duration_seconds":0,"num_turns":1,'
    '"usage":{"input_tokens":0,"output_tokens":0,"thinking_tokens":0,'
    '"cache_read_tokens":0,"total_tokens":0},"finished_reason":"error"}';

String _read(Directory dir, String name) =>
    File('${dir.path}/$name').readAsStringSync();

void main() {
  group('Given a codex that answers a review stage with its findings', () {
    final dir = tempDirPerTest('ritual_codex_');
    late StageResult result;
    setUp(() async {
      final codex = fakeAgent(
        dir(),
        name: 'codex',
        stdout: _codexEvents(jsonEncode(_findings)),
      );
      result = await CodexRunner(
        executable: codex.path,
      ).run(_request(dir(), Stage.review, schema: const {'type': 'object'}));
    });

    group('When the stage runs', () {
      test('Then the last agent message is the answer', () {
        expect(result.output, _findings);
      });

      test('Then cached input is recorded apart from new input', () {
        expect(result.usage.toJson(), {
          'input_tokens': 1000,
          'output_tokens': 300,
          'cache_read_tokens': 4000,
          'cache_creation_tokens': 0,
          'cost_usd': 0.0,
          'turns': 1,
        });
      });

      test('Then the prompt went in on stdin', () {
        expect(_read(dir(), 'stdin.txt'), 'Review the change.');
      });
    });
  });

  group('Given a codex whose review answer is not JSON', () {
    final dir = tempDirPerTest('ritual_codex_');
    late StageResult result;
    setUp(() async {
      final codex = fakeAgent(
        dir(),
        name: 'codex',
        stdout: _codexEvents('Looks good to me.'),
      );
      result = await CodexRunner(
        executable: codex.path,
      ).run(_request(dir(), Stage.review, schema: const {'type': 'object'}));
    });

    group('When the stage runs', () {
      test('Then it failed', () {
        expect(result.outcome, StageOutcome.failed);
      });
    });
  });

  group('Given a codex whose turn fails', () {
    final dir = tempDirPerTest('ritual_codex_');
    late StageResult result;
    setUp(() async {
      final codex = fakeAgent(
        dir(),
        name: 'codex',
        stdout: jsonEncode({
          'type': 'turn.failed',
          'error': {'message': 'usage limit reached'},
        }),
        exitCode: 1,
      );
      result = await CodexRunner(
        executable: codex.path,
      ).run(_request(dir(), Stage.implement));
    });

    group('When the stage runs', () {
      test('Then it failed with the turn error as the reason', () {
        expect(
          (result.outcome, result.error),
          (StageOutcome.failed, 'usage limit reached'),
        );
      });
    });
  });

  group('Given a review-stage request', () {
    group('When its codex arguments are built', () {
      late List<String> arguments;
      setUp(
        () => arguments = codexArguments(
          _request(Directory.systemTemp, Stage.review),
          schemaPath: 'schema.json',
        ),
      );

      test('Then they equal test/goldens/codex_args_review.txt', () {
        expectGolden(
          '${arguments.join('\n')}\n',
          'test/goldens/codex_args_review.txt',
        );
      });
    });

    group('When its agy arguments are built', () {
      late List<String> arguments;
      setUp(
        () => arguments = antigravityArguments(
          _request(
            Directory.systemTemp,
            Stage.review,
            schema: const {'type': 'object'},
          ),
        ),
      );

      test('Then they equal test/goldens/agy_args_review.txt', () {
        expectGolden(
          '${arguments.join('\n')}\n',
          'test/goldens/agy_args_review.txt',
        );
      });
    });
  });

  group('Given an implement-stage request', () {
    group('When its agy arguments are built', () {
      late List<String> arguments;
      setUp(
        () => arguments = antigravityArguments(
          _request(Directory.systemTemp, Stage.implement),
        ),
      );

      test('Then they equal test/goldens/agy_args_implement.txt', () {
        expectGolden(
          '${arguments.join('\n')}\n',
          'test/goldens/agy_args_implement.txt',
        );
      });
    });
  });

  group('Given an agy that answers a review stage with its findings', () {
    final dir = tempDirPerTest('ritual_agy_');
    late StageResult result;
    setUp(() async {
      final agy = fakeAgent(
        dir(),
        name: 'agy',
        stdout: jsonEncode({
          'conversation_id': 'c1',
          'status': 'SUCCESS',
          'response': 'Done.',
          'num_turns': 3,
          'structured_output': _findings,
          'usage': {
            'input_tokens': 900,
            'output_tokens': 100,
            'thinking_tokens': 50,
            'cache_read_tokens': 7000,
          },
        }),
      );
      result = await AntigravityRunner(
        executable: agy.path,
      ).run(_request(dir(), Stage.review, schema: const {'type': 'object'}));
    });

    group('When the stage runs', () {
      test('Then the structured output is the answer', () {
        expect(result.output, _findings);
      });

      test('Then thinking counts as output', () {
        expect(result.usage.outputTokens, 150);
      });
    });
  });

  group('Given an agy whose account is out of quota', () {
    final dir = tempDirPerTest('ritual_agy_');
    late StageResult result;
    setUp(() async {
      final agy = fakeAgent(
        dir(),
        name: 'agy',
        stdout: _agyQuota,
        stderr: 'Error: Individual quota reached.',
        exitCode: 3,
      );
      result = await AntigravityRunner(
        executable: agy.path,
      ).run(_request(dir(), Stage.implement));
    });

    group('When the stage runs', () {
      test('Then it failed', () {
        expect(result.outcome, StageOutcome.failed);
      });

      test('Then the quota message is the reason', () {
        expect(result.error, startsWith('Individual quota reached.'));
      });
    });
  });

  group('Given an agent that never finishes', () {
    final dir = tempDirPerTest('ritual_slow_agent_');
    late StageResult result;
    setUp(() async {
      final claude = File('${dir().path}/claude')
        ..writeAsStringSync('#!/bin/sh\nexec sleep 30\n');
      await Process.run('chmod', ['+x', claude.path]);
      result = await ClaudeCodeRunner(executable: claude.path).run(
        _request(
          dir(),
          Stage.implement,
          timeLimit: const Duration(milliseconds: 200),
        ),
      );
    });

    group('When the run time left runs out', () {
      test('Then the stage is stopped as over budget', () {
        expect(result.outcome, StageOutcome.budgetExceeded);
      });
    });
  });
}
