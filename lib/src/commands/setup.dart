import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/agents/agent_setup.dart';
import 'package:ritual_cli/src/intake/intake.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

const _usageExitCode = 64; // EX_USAGE

/// `ritual setup <agent>`: one-time global installation of Ritual on a coding agent.
class SetupCommand extends Command<int> {
  SetupCommand({
    StringSink? out,
    StringSink? err,
    Directory? home,
    String? Function({Directory? home})? resolveExecutable,
  }) : _out = out ?? stdout,
       _err = err ?? stderr,
       _home = home,
       _resolveExecutable = resolveExecutable ?? resolveRitualExecutable {
    argParser
      ..addFlag(
        'force',
        abbr: 'f',
        negatable: false,
        help: 'Overwrite existing Ritual plugin and skill files.',
      )
      ..addFlag(
        'user-config',
        negatable: false,
        help:
            'For Claude Code: write user-level skills and hooks to ~/.claude '
            'instead of using the Claude Code plugin marketplace.',
      )
      ..addOption('home', hide: true, help: 'Override home directory.');
  }

  final StringSink _out;
  final StringSink _err;
  final Directory? _home;
  final String? Function({Directory? home}) _resolveExecutable;

  @override
  final name = 'setup';
  @override
  final description =
      'Install Ritual globally on a coding agent (one-time setup).';
  @override
  String get invocation =>
      'ritual setup <claude|antigravity|codex|cursor> [--force]';

  @override
  Future<int> run() async {
    final rest = argResults!.rest;
    if (rest.length != 1) {
      _err.writeln('Usage: $invocation');
      return _usageExitCode;
    }
    final agent = Agent.values
        .where((candidate) => candidate.id == rest.first)
        .firstOrNull;
    if (agent == null) {
      final choices = [for (final item in Agent.values) item.id].join(', ');
      _err.writeln('Unknown agent "${rest.first}". Expected one of: $choices.');
      return _usageExitCode;
    }
    final home = _resolveHome();
    if (home == null) {
      _err.writeln(
        'Could not determine your home directory (HOME / USERPROFILE is unset).',
      );
      return 1;
    }
    final force = argResults!.flag('force');
    final userConfig = argResults!.flag('user-config');
    final executable = _resolveExecutable(home: home);
    if (agent == Agent.claude && !userConfig) {
      return _guideClaudePlugin(home, executable);
    }
    final skills = await packagedAgentSkills();
    final steps = setUpGlobalAgent(
      home,
      agent,
      skills,
      ritualExecutable: executable,
      force: force,
    );
    _printSteps(agent, home, steps, executable);
    return 0;
  }

  Directory? _resolveHome() {
    final override = argResults!.option('home');
    if (override != null && override.isNotEmpty) return Directory(override);
    if (_home != null) return _home;
    final envHome = userHomePath();
    return envHome == null ? null : Directory(envHome);
  }

  int _guideClaudePlugin(Directory home, String? executable) {
    final installed = _hasClaudePlugin(home);
    _out.writeln('Claude Code:');
    if (installed) {
      _out.writeln('  Ritual plugin is installed in Claude Code.');
    } else {
      _out
        ..writeln(
          '  Recommended: install the Ritual plugin inside Claude Code:',
        )
        ..writeln('    /plugin marketplace add steach-dev/ritual')
        ..writeln('    /plugin install ritual@ritual')
        ..writeln(
          '  Or run `ritual setup claude --user-config` for user-level skills '
          'and hooks without the marketplace.',
        );
    }
    if (executable == null) {
      _out.writeln(
        '  Note: `ritual` was not found on PATH or in ~/.pub-cache/bin.',
      );
    }
    return 0;
  }

  void _printSteps(
    Agent agent,
    Directory home,
    List<SetupStep> steps,
    String? executable,
  ) {
    _out.writeln('${agent.label} (${home.path}):');
    for (final (:path, :outcome) in steps) {
      _out.writeln(
        outcome == SetupOutcome.unreadable
            ? '  $path: not a JSON object, left alone; add the ritual entry by hand'
            : '  $path: ${outcome.name}',
      );
    }
    if (executable == null) {
      _out.writeln(
        '  Note: `ritual` was not found on PATH; configs use bare `ritual`.',
      );
    }
    if (agent == Agent.antigravity) {
      _out.writeln(
        '  Antigravity loads plugins automatically on the next turn. '
        'Run `ritual init` in any Dart/Flutter project to enable stop-hook checks.',
      );
    } else if (agent == Agent.claude) {
      _out.writeln(
        '  To register the MCP server globally in Claude Code, also run:\n'
        '    claude mcp add --scope user ritual -- ${executable ?? 'ritual'} mcp',
      );
    }
  }
}

bool _hasClaudePlugin(Directory home) {
  final file = File(
    pathlib.join(home.path, '.claude', 'plugins', 'installed_plugins.json'),
  );
  if (!file.existsSync()) return false;
  return file.readAsStringSync().contains('ritual@ritual');
}
