import 'dart:io';

import 'package:args/command_runner.dart';

import 'package:ritual_cli/src/agents/agent_setup.dart';
import 'package:ritual_cli/src/commands/project_option.dart';
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/config/config_file.dart';
import 'package:ritual_cli/src/config/config_reader.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/init/proposal.dart';
import 'package:ritual_cli/src/intake/intake.dart';
import 'package:ritual_cli/src/project.dart';

const _configExitCode = 78; // EX_CONFIG

/// Runtime paths under `.ritual/` that never belong in git (contracts and skills may).
const _runtimePaths = ['.ritual/index.json', '.ritual/runs/', '.ritual/wt/'];

/// `ritual init [--project <dir>]`: detect, index, propose a config, ask one batch of questions,
/// then write `ritual.yaml` (or show the diff against the existing one and ask before replacing).
class InitCommand extends Command<int> with ProjectOption {
  /// [readLine] supplies answers (stdin by default) so tests can script them.
  InitCommand({StringSink? out, StringSink? err, String? Function()? readLine})
    : _out = out ?? stdout,
      _err = err ?? stderr,
      _readLine = readLine ?? stdin.readLineSync {
    addProjectOption();
    argParser
      ..addMultiOption(
        'agent',
        allowed: [for (final agent in Agent.values) agent.id],
        help:
            'Set up this coding agent for Ritual in the project (repeatable). '
            'Without it, init asks (or skips under --yes).',
      )
      ..addFlag(
        'yes',
        abbr: 'y',
        negatable: false,
        help: 'Accept defaults without prompting (for agents and CI).',
      );
  }

  final StringSink _out;
  final StringSink _err;
  final String? Function() _readLine;

  @override
  final name = 'init';
  @override
  final description = 'Detect the project and write ritual.yaml.';
  @override
  String get invocation =>
      'ritual init [--project <dir>] [--yes] '
      '[--agent claude|antigravity|codex|cursor]';

  @override
  Future<int> run() async {
    final root = projectRootOrArgument;
    final InitProposal proposal;
    final ProjectProfile profile;
    try {
      final project = openProject(root);
      profile = project.profile;
      proposal = propose(profile, project.index);
    } on ProjectUnavailable catch (error) {
      _err.writeln(error.message);
      return error.exitCode;
    }
    _describe(profile, proposal);
    final nonInteractive = argResults!.flag('yes');
    final prompter = _Prompter(
      _out,
      nonInteractive ? () => null : _readLine,
      nonInteractive: nonInteractive,
    );
    final config = proposal.toConfig(_ask(proposal, prompter));
    final exitCode = _save(root, config, prompter);
    if (exitCode != 0) return exitCode;
    _ignoreRuntimePaths(root);
    _offerAgentSection(root, prompter);
    await _setUpAgents(root, prompter);
    return 0;
  }

  /// Gives the chosen agents Ritual's skills, MCP server, and stop hook.
  Future<void> _setUpAgents(Directory root, _Prompter prompter) async {
    final chosen = argResults!.multiOption('agent');
    final agents = chosen.isNotEmpty
        ? [
            for (final id in chosen)
              Agent.values.firstWhere((agent) => agent.id == id),
          ]
        : [
            ?prompter.choose<Agent?>(
              'Set up a coding agent in this project (skills, MCP server, stop hook)?',
              [null, ...Agent.values],
              (agent) => agent?.id ?? 'none',
            ),
          ];
    if (agents.isEmpty) return;
    final skills = await packagedAgentSkills();
    for (final agent in agents) {
      _out.writeln('${agent.label}:');
      for (final (:path, :outcome) in setUpAgent(root, agent, skills)) {
        _out.writeln(
          outcome == SetupOutcome.unreadable
              ? '  $path: not a JSON object, left alone; add the ritual entry by hand'
              : '  $path: ${outcome.name}',
        );
      }
    }
  }

  void _describe(ProjectProfile profile, InitProposal proposal) {
    _out
      ..writeln('Project: ${profile.name} (${profile.kind.id})')
      ..writeln(
        'Frameworks: ${_list([for (final MapEntry(:key, :value) in profile.frameworks.entries) '${key.name} ${value.id}'])}',
      )
      ..writeln(
        'Platforms: ${_list([for (final platform in profile.platforms) platform.name])}',
      )
      ..writeln(
        'Traits: ${_list([for (final trait in profile.traits) trait.id])}',
      )
      ..writeln(
        'Sweep surfaces: ${_list([for (final surface in proposal.surfaces) '${surface.width}x${surface.height}@${surface.textScale}'])}',
      );
    if (proposal.designSystem case final design?) {
      _out.writeln(
        'Design system: ${design.package ?? 'in-house'} '
        '(components: ${_list(design.components)}; tokens: ${_list(design.tokens)})',
      );
    }
    if (proposal.layers.isEmpty) {
      _out.writeln(
        'Layers: no known layout found (edit ritual.yaml to add rules)',
      );
      return;
    }
    _out.writeln('Layers:');
    for (final layer in proposal.layers) {
      _out.writeln('  ${layer.name} may import: ${_list(layer.mayImport)}');
    }
    if (proposal.violations.isNotEmpty) {
      _out.writeln(
        '  ${proposal.violations.length} existing import(s) break these rules:',
      );
      for (final violation in proposal.violations) {
        _out.writeln('    $violation');
      }
    }
  }

  InitAnswers _ask(InitProposal proposal, _Prompter prompter) => (
    enforceLayers:
        proposal.layers.isNotEmpty &&
        prompter.confirm('Enforce these layer rules on agent changes?'),
    requireTests: prompter.confirm('Require tests for new public API?'),
    stateFramework: proposal.stateCandidates.length > 1
        ? prompter.choose<Framework>(
            'Several state libraries found. Which should new code use?',
            proposal.stateCandidates,
            (framework) => framework.id,
          )
        : null,
    useDesignSystem:
        proposal.designSystem != null &&
        prompter.confirm('Make agents build UI with this design system?'),
  );

  int _save(Directory root, RitualConfig config, _Prompter prompter) {
    switch (loadConfig(root)) {
      case ConfigMissing():
        writeConfig(root, config);
        _out.writeln('Wrote ${RitualConfig.fileName}.');
      case ConfigLoaded(config: final existing):
        final changes = diffConfigs(existing, config);
        if (changes.isEmpty) {
          _out.writeln('${RitualConfig.fileName} is up to date.');
          return 0;
        }
        _out.writeln('${RitualConfig.fileName} differs from this proposal:');
        for (final change in changes) {
          _out.writeln('  $change');
        }
        if (prompter.confirm('Replace it?', byDefault: false)) {
          writeConfig(root, config, overwrite: true);
          _out.writeln('Updated ${RitualConfig.fileName}.');
        } else {
          _out.writeln('Left ${RitualConfig.fileName} unchanged.');
        }
      case ConfigInvalid(:final errors):
        _err.writeln(
          '${RitualConfig.fileName} is invalid:\n${errors.join('\n')}',
        );
        return _configExitCode;
    }
    return 0;
  }
}

const _agentSectionHeading = '## Ritual';

/// Points the project's agents at Ritual's MCP tools (asked, default no; never added twice).
const _agentSection = '\n$_agentSectionHeading\n\n$ritualWorkflowRule';

String _list(List<String> items) => items.isEmpty ? 'none' : items.join(', ');

/// Adds the runtime paths `.gitignore` doesn't already cover.
void _ignoreRuntimePaths(Directory root) {
  final file = File('${root.path}/.gitignore');
  final content = file.existsSync() ? file.readAsStringSync() : '';
  final lines = content.split('\n').map((line) => line.trim()).toSet();
  if (lines.contains('.ritual/')) return;
  final missing = _runtimePaths.where((path) => !lines.contains(path)).toList();
  if (missing.isEmpty) return;
  final separator = content.isEmpty || content.endsWith('\n') ? '' : '\n';
  file.writeAsStringSync(
    '$content$separator# Ritual runtime files\n${missing.join('\n')}\n',
  );
}

void _offerAgentSection(Directory root, _Prompter prompter) {
  final doc = agentDocs
      .map((name) => File('${root.path}/$name'))
      .where((file) => file.existsSync())
      .firstOrNull;
  if (doc == null || doc.readAsStringSync().contains(_agentSectionHeading)) {
    return;
  }
  final name = doc.uri.pathSegments.last;
  if (prompter.confirm(
    'Add a short Ritual section to $name?',
    byDefault: false,
  )) {
    doc.writeAsStringSync(_agentSection, mode: FileMode.append);
  }
}

/// Line-based questions: an empty answer or end of input takes the default; anything
/// unrecognised asks again.
class _Prompter {
  _Prompter(this._out, this._readLine, {this.nonInteractive = false});

  final StringSink _out;
  final String? Function() _readLine;
  final bool nonInteractive;

  bool confirm(String question, {bool byDefault = true}) {
    if (nonInteractive) return byDefault;
    while (true) {
      _out.write('$question ${byDefault ? '[Y/n]' : '[y/N]'} ');
      switch (_readLine()?.trim().toLowerCase()) {
        case null || '':
          return byDefault;
        case 'y' || 'yes':
          return true;
        case 'n' || 'no':
          return false;
      }
    }
  }

  /// Picks one of [options] by its [label]; the first option is the default.
  T choose<T>(String question, List<T> options, String Function(T) label) {
    if (nonInteractive) return options.first;
    final labels = [for (final option in options) label(option)];
    while (true) {
      _out.write('$question [${labels.join('/')}] ');
      final answer = _readLine()?.trim();
      if (answer == null || answer.isEmpty) return options.first;
      final index = labels.indexOf(answer);
      if (index >= 0) return options[index];
    }
  }
}
