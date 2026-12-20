import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/agents/agent_setup.dart';
import 'package:ritual_cli/src/commands/setup.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';
import 'package:test/test.dart';

import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

const _skills = (intake: 'intake skill', verify: 'verify skill');

Map<String, Object?> _json(String text) =>
    jsonDecode(text) as Map<String, Object?>;

void main() {
  group('Given a project whose .mcp.json already has another server', () {
    final root = tempDirPerTest('ritual_setup_');
    setUp(
      () => writeFile(
        root(),
        '.mcp.json',
        '{"mcpServers": {"figma": {"command": "figma-mcp"}}}',
      ),
    );

    group('When Claude Code is set up', () {
      late Map<String, Object?> servers;
      setUp(() {
        setUpAgent(root(), Agent.claude, _skills);
        servers =
            _json(readFile(root(), '.mcp.json'))['mcpServers']!
                as Map<String, Object?>;
      });

      test('Then the ritual server joins the existing one', () {
        expect(servers.keys, ['figma', 'ritual']);
      });

      test('Then Claude gets both skills and guarded stop hooks', () {
        expect(
          readFile(root(), '.claude/skills/ritual-verify/SKILL.md'),
          startsWith('verify skill'),
        );
        expect(
          readFile(root(), '.claude/settings.json'),
          contains('"timeout": 600'),
        );
      });
    });
  });

  group('Given a project whose .mcp.json starts ritual its own way', () {
    final root = tempDirPerTest('ritual_setup_');
    const custom =
        '{"mcpServers": {"ritual": {"command": "fvm", "args": ["dart", "run", "ritual", "mcp"]}}}';
    setUp(() => writeFile(root(), '.mcp.json', custom));

    group('When Claude Code is set up', () {
      setUp(() => setUpAgent(root(), Agent.claude, _skills));

      test('Then its ritual entry is kept', () {
        expect(readFile(root(), '.mcp.json'), custom);
      });
    });
  });

  group('Given a project whose .mcp.json is not valid JSON', () {
    final root = tempDirPerTest('ritual_setup_');
    late List<SetupStep> steps;
    setUp(() => writeFile(root(), '.mcp.json', '{"mcpServers": '));

    group('When Claude Code is set up', () {
      setUp(() => steps = setUpAgent(root(), Agent.claude, _skills));

      test('Then the file is left as it was', () {
        expect(readFile(root(), '.mcp.json'), '{"mcpServers": ');
      });

      test('Then the file is reported unreadable', () {
        expect(
          steps,
          contains((path: '.mcp.json', outcome: SetupOutcome.unreadable)),
        );
      });
    });
  });

  group('Given a project with its own ritual-intake skill', () {
    final root = tempDirPerTest('ritual_setup_');
    setUp(
      () => writeFile(
        root(),
        '.claude/skills/ritual-intake/SKILL.md',
        'my edited skill',
      ),
    );

    group('When Claude Code is set up', () {
      setUp(() => setUpAgent(root(), Agent.claude, _skills));

      test('Then the edited skill is kept', () {
        expect(
          readFile(root(), '.claude/skills/ritual-intake/SKILL.md'),
          'my edited skill',
        );
      });
    });
  });

  group('Given a project whose Codex config sets a model', () {
    final root = tempDirPerTest('ritual_setup_');
    setUp(() => writeFile(root(), '.codex/config.toml', 'model = "gpt-6"'));

    group('When Codex is set up', () {
      setUp(() => setUpAgent(root(), Agent.codex, _skills));

      test('Then the ritual server table follows the existing setting', () {
        expect(
          readFile(root(), '.codex/config.toml'),
          'model = "gpt-6"\n\n[mcp_servers.ritual]\n'
          'command = "ritual"\nargs = ["mcp"]\n',
        );
      });

      test('Then Codex stop hook has a 600s timeout and command guard', () {
        final hooksText = readFile(root(), '.codex/hooks.json');
        expect(hooksText, contains('"timeout": 600'));
        expect(hooksText, contains(jsonEncode(guardedHookCommand('stop'))));
      });
    });

    group('When Codex is set up twice', () {
      setUp(() {
        setUpAgent(root(), Agent.codex, _skills);
        setUpAgent(root(), Agent.codex, _skills);
      });

      test('Then the ritual server table appears once', () {
        expect(
          '[mcp_servers.ritual]'
              .allMatches(readFile(root(), '.codex/config.toml'))
              .length,
          1,
        );
      });
    });
  });

  group('Given a project whose Cursor hooks already format edited files', () {
    final root = tempDirPerTest('ritual_setup_');
    setUp(
      () => writeFile(
        root(),
        '.cursor/hooks.json',
        '{"version": 1, "hooks": {"afterFileEdit": [{"command": "fmt.sh"}], '
            '"stop": [{"command": "audit.sh"}]}}',
      ),
    );

    group('When Cursor is set up', () {
      late Map<String, Object?> hooks;
      setUp(() {
        setUpAgent(root(), Agent.cursor, _skills);
        hooks =
            _json(readFile(root(), '.cursor/hooks.json'))['hooks']!
                as Map<String, Object?>;
      });

      test('Then the ritual stop hook runs after the existing one', () {
        expect(hooks['stop'], [
          {'command': 'audit.sh'},
          {
            'command': guardedHookCommand('stop'),
            'loop_limit': 1,
            'timeout': 600,
          },
        ]);
      });

      test('Then the existing edit hook is kept', () {
        expect(hooks['afterFileEdit'], [
          {'command': 'fmt.sh'},
        ]);
      });
    });
  });

  group('Given a project without agent files', () {
    final root = tempDirPerTest('ritual_setup_');

    group('When Antigravity is set up in the workspace', () {
      late List<SetupStep> steps;
      setUp(() => steps = setUpAgent(root(), Agent.antigravity, _skills));

      test('Then a complete Antigravity workspace plugin is written', () {
        expect(steps, [
          (
            path: '.agents/plugins/ritual/plugin.json',
            outcome: SetupOutcome.written,
          ),
          (
            path: '.agents/plugins/ritual/mcp_config.json',
            outcome: SetupOutcome.written,
          ),
          (
            path: '.agents/plugins/ritual/hooks.json',
            outcome: SetupOutcome.written,
          ),
          (
            path: '.agents/plugins/ritual/rules/AGENTS.md',
            outcome: SetupOutcome.written,
          ),
          (
            path: '.agents/plugins/ritual/skills/ritual-intake/SKILL.md',
            outcome: SetupOutcome.written,
          ),
          (
            path: '.agents/plugins/ritual/skills/ritual-verify/SKILL.md',
            outcome: SetupOutcome.written,
          ),
        ]);
      });

      test('Then the plugin stop hook has a 600s timeout and guard', () {
        expect(
          _json(readFile(root(), '.agents/plugins/ritual/hooks.json')),
          containsPair(
            'ritual',
            containsPair('Stop', [
              {
                'type': 'command',
                'command': guardedHookCommand('stop'),
                'timeout': 600,
              },
            ]),
          ),
        );
      });
    });
  });

  group('Given a clean home directory', () {
    final home = tempDirPerTest('ritual_global_setup_');

    group('When `ritual setup antigravity` runs with a resolved binary', () {
      late int exitCode;
      late String output;
      setUp(() async {
        final buffer = StringBuffer();
        final runner = CommandRunner<int>('ritual', 'test')
          ..addCommand(
            SetupCommand(
              out: buffer,
              err: buffer,
              home: home(),
              resolveExecutable: ({Directory? home}) =>
                  '/Users/dev/.pub-cache/bin/ritual',
            ),
          );
        exitCode = await runner.run(['setup', 'antigravity']) ?? -1;
        output = buffer.toString();
      });

      test('Then it exits 0 and writes the global Antigravity plugin', () {
        expect(exitCode, 0);
        expect(output, contains('.gemini/config/plugins/ritual/plugin.json'));
      });

      test('Then mcp_config.json pins the resolved ritual executable path', () {
        final config = _json(
          readFile(home(), '.gemini/config/plugins/ritual/mcp_config.json'),
        );
        expect(config['mcpServers'], {
          'ritual': {
            'command': '/Users/dev/.pub-cache/bin/ritual',
            'args': ['mcp'],
          },
        });
      });
    });

    group('When `ritual setup claude` runs without the marketplace plugin', () {
      late int exitCode;
      late String output;
      setUp(() async {
        final buffer = StringBuffer();
        final runner = CommandRunner<int>('ritual', 'test')
          ..addCommand(
            SetupCommand(
              out: buffer,
              err: buffer,
              home: home(),
              resolveExecutable: ({Directory? home}) =>
                  '/Users/dev/.pub-cache/bin/ritual',
            ),
          );
        exitCode = await runner.run(['setup', 'claude']) ?? -1;
        output = buffer.toString();
      });

      test('Then it prints the Claude plugin install instructions', () {
        expect(exitCode, 0);
        expect(output, contains('/plugin install ritual@ritual'));
      });
    });
  });

  group('Given a project with Ritual-managed skills installed', () {
    final root = tempDirPerTest('ritual_refresh_');
    setUp(() => setUpAgent(root(), Agent.claude, _skills));

    group('When setup runs again with upgraded skills and no user edits', () {
      late List<SetupStep> steps;
      setUp(
        () => steps = setUpAgent(root(), Agent.claude, (
          intake: 'intake skill v2',
          verify: 'verify skill v2',
        )),
      );

      test('Then untouched Ritual skills auto-refresh to the latest text', () {
        expect(
          steps,
          contains((
            path: '.claude/skills/ritual-verify/SKILL.md',
            outcome: SetupOutcome.updated,
          )),
        );
        expect(
          readFile(root(), '.claude/skills/ritual-verify/SKILL.md'),
          startsWith('verify skill v2'),
        );
      });
    });

    group(
      'When the user edits a managed skill and setup runs with a newer version',
      () {
        late List<SetupStep> steps;
        setUp(() {
          final current = readFile(
            root(),
            '.claude/skills/ritual-verify/SKILL.md',
          );
          writeFile(
            root(),
            '.claude/skills/ritual-verify/SKILL.md',
            'custom note\n$current',
          );
          steps = setUpAgent(root(), Agent.claude, (
            intake: 'intake skill v2',
            verify: 'verify skill v2',
          ));
        });

        test(
          'Then the user-edited skill is preserved while untouched skills refresh',
          () {
            expect(
              steps,
              contains((
                path: '.claude/skills/ritual-verify/SKILL.md',
                outcome: SetupOutcome.present,
              )),
            );
            expect(
              readFile(root(), '.claude/skills/ritual-verify/SKILL.md'),
              startsWith('custom note\nverify skill'),
            );
            expect(
              readFile(root(), '.claude/skills/ritual-intake/SKILL.md'),
              startsWith('intake skill v2'),
            );
          },
        );
      },
    );
  });

  group('Given Windows hook and home environment helpers', () {
    group('When a guarded Windows hook command is built', () {
      late String bare;
      late String pinned;
      late String? home;
      setUp(() {
        bare = guardedHookCommand('stop', windows: true);
        pinned = guardedHookCommand(
          'stop',
          executable: r'C:\Users\dev\AppData\Local\Pub\Cache\bin\ritual.bat',
          windows: true,
        );
        home = userHomePath(const {'USERPROFILE': r'C:\Users\dev'});
      });

      test('Then Windows cmd guards and USERPROFILE fallback work cleanly', () {
        expect(bare, contains('where ritual'));
        expect(bare, contains('exit /b 0'));
        expect(pinned, contains('if exist'));
        expect(pinned, contains('ritual.bat'));
        expect(home, r'C:\Users\dev');
      });
    });
  });
}
