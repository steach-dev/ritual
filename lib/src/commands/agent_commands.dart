import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:dart_mcp/stdio.dart';
import 'package:ritual/src/context/context_pack.dart';
import 'package:ritual/src/mcp/server.dart';
import 'package:ritual/src/project.dart';

/// `ritual context "<goal>"`: prints the context pack an agent stage would get for [goal].
class ContextCommand extends Command<int> {
  ContextCommand({StringSink? out, StringSink? err})
    : _out = out ?? stdout,
      _err = err ?? stderr {
    argParser
      ..addOption(
        'budget',
        defaultsTo: '$defaultBudgetTokens',
        help: 'Approximate token budget.',
      )
      ..addOption('project', defaultsTo: '.', help: 'Project directory.');
  }

  final StringSink _out;
  final StringSink _err;

  @override
  final name = 'context';
  @override
  final description = 'Print a context pack for a goal.';
  @override
  String get invocation => 'ritual context "<goal>" [--budget <tokens>]';

  @override
  int run() {
    final goal = argResults!.rest.join(' ').trim();
    final budget = int.tryParse(argResults!.option('budget')!);
    if (goal.isEmpty) usageException('Give a goal.');
    if (budget == null || budget <= 0) {
      usageException('--budget must be a positive integer.');
    }
    try {
      final project = openProject(Directory(argResults!.option('project')!));
      _out.write(buildPack(project, goal, budgetTokens: budget).toMarkdown());
      return 0;
    } on ProjectUnavailable catch (error) {
      _err.writeln(error.message);
      return error.exitCode;
    }
  }
}

/// `ritual mcp`: serves Ritual's tools over MCP on stdio until the client disconnects.
class McpCommand extends Command<int> {
  McpCommand() {
    argParser.addOption('project', defaultsTo: '.', help: 'Project directory.');
  }

  @override
  final name = 'mcp';
  @override
  final description = 'Serve Ritual tools over MCP (stdio).';

  @override
  Future<int> run() async {
    final server = RitualMcpServer(
      stdioChannel(input: stdin, output: stdout),
      root: Directory(argResults!.option('project')!),
    );
    await server.done;
    return 0;
  }
}
