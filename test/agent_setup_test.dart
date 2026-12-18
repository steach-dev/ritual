import 'dart:convert';

import 'package:ritual_cli/src/agents/agent_setup.dart';
import 'package:test/test.dart';

import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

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
        setUpAgent(root(), Agent.claude, 'skill');
        servers =
            _json(readFile(root(), '.mcp.json'))['mcpServers']!
                as Map<String, Object?>;
      });

      test('Then the ritual server joins the existing one', () {
        expect(servers.keys, ['figma', 'ritual']);
      });
    });
  });

  group('Given a project whose .mcp.json starts ritual its own way', () {
    final root = tempDirPerTest('ritual_setup_');
    const custom =
        '{"mcpServers": {"ritual": {"command": "fvm", "args": ["dart", "run", "ritual", "mcp"]}}}';
    setUp(() => writeFile(root(), '.mcp.json', custom));

    group('When Claude Code is set up', () {
      setUp(() => setUpAgent(root(), Agent.claude, 'skill'));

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
      setUp(() => steps = setUpAgent(root(), Agent.claude, 'skill'));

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
      setUp(() => setUpAgent(root(), Agent.claude, 'shipped skill'));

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
      setUp(() => setUpAgent(root(), Agent.codex, 'skill'));

      test('Then the ritual server table follows the existing setting', () {
        expect(
          readFile(root(), '.codex/config.toml'),
          'model = "gpt-6"\n\n[mcp_servers.ritual]\n'
          'command = "ritual"\nargs = ["mcp"]\n',
        );
      });
    });

    group('When Codex is set up twice', () {
      setUp(() {
        setUpAgent(root(), Agent.codex, 'skill');
        setUpAgent(root(), Agent.codex, 'skill');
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
        setUpAgent(root(), Agent.cursor, 'skill');
        hooks =
            _json(readFile(root(), '.cursor/hooks.json'))['hooks']!
                as Map<String, Object?>;
      });

      test('Then the ritual stop hook runs after the existing one', () {
        expect(hooks['stop'], [
          {'command': 'audit.sh'},
          {'command': 'ritual hook stop', 'loop_limit': 1},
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

    group('When Antigravity is set up', () {
      late List<SetupStep> steps;
      setUp(() => steps = setUpAgent(root(), Agent.antigravity, 'skill'));

      test('Then the skill, MCP server and hooks are written', () {
        expect(steps, [
          (
            path: '.agents/skills/ritual-intake/SKILL.md',
            outcome: SetupOutcome.written,
          ),
          (path: '.agents/mcp_config.json', outcome: SetupOutcome.written),
          (path: '.agents/hooks.json', outcome: SetupOutcome.written),
        ]);
      });

      test('Then the stop hook gets time for a full verify', () {
        expect(
          _json(readFile(root(), '.agents/hooks.json')),
          containsPair(
            'ritual',
            containsPair('Stop', [
              {
                'type': 'command',
                'command': 'ritual hook stop',
                'timeout': 600,
              },
            ]),
          ),
        );
      });
    });
  });
}
