import 'package:args/command_runner.dart';

/// Exit code for commands whose implementation hasn't landed yet (EX_SOFTWARE).
const notImplementedExitCode = 70;

/// Builds the `ritual` command tree. Commands are stubs until their feature lands
/// (see feature_list.json); each reports which feature implements it.
CommandRunner<int> buildCli() {
  final runner = CommandRunner<int>(
    'ritual',
    'AI development harness for Dart and Flutter.',
  );
  const stubs = {
    'doctor': ('Print the detected project profile and toolchain.', 'feat-003'),
    'init': ('Detect the project and write ritual.yaml.', 'feat-007'),
    'index': ('Build or update the project symbol index.', 'feat-006'),
    'find': ('Search the symbol index.', 'feat-006'),
    'context': ('Print a context pack for a goal.', 'feat-008'),
    'verify': ('Run verification gates on current changes.', 'feat-012'),
    'task': ('Create, check or revise a task contract.', 'feat-013'),
    'run': (
      'Run a task autonomously and write a verification bundle.',
      'feat-015',
    ),
    'mcp': ('Serve Ritual tools over MCP (stdio).', 'feat-008'),
  };
  for (final MapEntry(key: name, value: (description, feature))
      in stubs.entries) {
    runner.addCommand(_StubCommand(name, description, feature));
  }
  return runner;
}

class _StubCommand extends Command<int> {
  _StubCommand(this.name, this.description, this.feature);

  @override
  final String name;
  @override
  final String description;
  final String feature;

  @override
  int run() {
    print('`ritual $name` is not implemented yet ($feature).');
    return notImplementedExitCode;
  }
}
