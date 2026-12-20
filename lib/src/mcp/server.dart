import 'dart:io';

import 'package:dart_mcp/server.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/context/context_pack.dart';
import 'package:ritual_cli/src/contract/contract_check.dart';
import 'package:ritual_cli/src/design/design_system.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/init/proposal.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/skills/skill.dart';
import 'package:ritual_cli/src/verify/verify.dart';
import 'package:ritual_cli/src/version.dart';

const _defaultResultLimit = 25;
const _initTip =
    'Tip: no ritual.yaml found; using detected defaults. '
    'Run `ritual init --yes` to save ritual.yaml and enable automatic stop-hook checks.';

/// The tools `ritual mcp` serves.
enum RitualTool {
  find(
    'ritual_find',
    'Find project symbols whose name contains `query`; exact matches first.',
  ),
  similar(
    'ritual_similar',
    'Find project symbols named with the same words as `name` '
        '(AppPrimaryButton ~ ButtonPrimary). Call before creating a new class or widget.',
  ),
  context(
    'ritual_context',
    'A budgeted context pack for a free-text `goal`: project rules, matching skills, '
        'related files, the APIs they use, and existing symbols to reuse.',
  ),
  conventions(
    'ritual_conventions',
    "The project's rules from ritual.yaml: generated files, layers, tests, "
        'chosen frameworks, design system, and matching skills.',
  ),
  skills(
    'ritual_skills',
    'Dart and Flutter best-practice skills that match this project '
        '(bundled + .ritual/skills/*.md). Call before writing code.',
  ),
  dependents(
    'ritual_dependents',
    'Files that import the project file at `path`, and the tests that cover it.',
  ),
  contractCheck(
    'ritual_contract_check',
    'Validate a task contract (contract.yaml text in `contract`) against the project: '
        'every problem with its path, or "valid". Call until valid before writing it.',
  ),
  verify(
    'ritual_verify',
    'Run the verification gates (read-only) on the working tree against git ref `base` '
        "(default HEAD), with task `task_id`'s contract when given: gate table and fixes.",
  );

  const RitualTool(this.id, this.description);

  final String id;
  final String description;

  Tool get definition => Tool(
    name: id,
    description: description,
    inputSchema: switch (this) {
      find => _queryWithKind('query', 'Part of a symbol name.'),
      similar => _queryWithKind(
        'name',
        'A symbol name you are about to create.',
      ),
      context => _withProject(
        {
          'goal': Schema.string(description: 'What the change should achieve.'),
          'budget_tokens': Schema.int(
            description:
                'Approximate size limit (default $defaultBudgetTokens).',
          ),
        },
        required: const ['goal'],
      ),
      conventions => _withProject(const {}),
      skills => _withProject({
        'name': Schema.string(
          description: 'Optional skill name to read; omit for all matching.',
        ),
      }),
      verify => _withProject({
        'base': Schema.string(description: 'Git ref (default HEAD).'),
        'task_id': Schema.string(description: 'Task id with a contract.'),
        'package': Schema.string(
          description: 'Optional workspace/Melos member name or relative path.',
        ),
        'affected': Schema.bool(
          description:
              'Fast mode: run only affected tests and skip cold dart fix checks.',
        ),
      }),
      contractCheck => _withProject(
        {'contract': Schema.string(description: 'The contract.yaml text.')},
        required: const ['contract'],
      ),
      dependents => _withProject(
        {
          'path': Schema.string(
            description: 'Project-relative file path, e.g. lib/a.dart.',
          ),
        },
        required: const ['path'],
      ),
    },
  );
}

final _projectSchema = Schema.string(
  description: 'Optional project directory (defaults to the server workspace).',
);

ObjectSchema _withProject(
  Map<String, Schema> properties, {
  List<String> required = const [],
}) => ObjectSchema(
  properties: {...properties, 'project': _projectSchema},
  required: required.isEmpty ? null : required,
);

ObjectSchema _queryWithKind(String key, String description) => _withProject(
  {
    key: Schema.string(description: description),
    'kind': Schema.string(
      description:
          'Only this kind: ${[for (final kind in SymbolKind.values) kind.id].join(', ')}.',
    ),
    'limit': Schema.int(
      description: 'Maximum results to return (default $_defaultResultLimit).',
    ),
  },
  required: [key],
);

/// An argument missing or of the wrong type; reported to the client as a tool error.
class _BadArgument implements Exception {
  const _BadArgument(this.message);

  final String message;
}

/// Serves Ritual's deterministic tools over MCP for the project at [root]. Every call
/// refreshes the index incrementally so answers match the files on disk.
base class RitualMcpServer extends MCPServer with ToolsSupport {
  RitualMcpServer(super.channel, {required this.root})
    : super.fromStreamChannel(
        implementation: Implementation(name: 'ritual', version: ritualVersion),
        instructions:
            'Ritual knows this Dart/Flutter project: call ritual_conventions and '
            'ritual_skills before changing code, call ritual_similar before creating '
            'a new class or widget, and call ritual_verify before reporting done.',
      ) {
    for (final tool in RitualTool.values) {
      registerTool(tool.definition, (request) => _call(tool, request));
    }
  }

  final Directory root;

  Future<CallToolResult> _call(RitualTool tool, CallToolRequest request) async {
    final arguments = request.arguments ?? const <String, Object?>{};
    final target = _targetDir(arguments);
    try {
      if (tool == RitualTool.verify) {
        final report = await _verify(target, arguments);
        return CallToolResult(
          content: [TextContent(text: report.toText())],
          structuredContent: report.toJson(),
        );
      }
      final project = openProject(target);
      final text = await _answer(tool, project, arguments);
      return CallToolResult(content: [TextContent(text: text)]);
    } on ProjectUnavailable catch (error) {
      return _error(error.message);
    } on _BadArgument catch (error) {
      return _error(error.message);
    }
  }

  Directory _targetDir(Map<String, Object?> arguments) =>
      switch (arguments['project']) {
        final String path when path.isNotEmpty => Directory(path),
        _ => root,
      };

  Future<VerifyReport> _verify(
    Directory target,
    Map<String, Object?> arguments,
  ) => verify(
    target,
    options: VerifyOptions(
      base: switch (arguments['base']) {
        final String base when base.isNotEmpty => base,
        _ => 'HEAD',
      },
      taskId: switch (arguments['task_id']) {
        final String id when id.isNotEmpty => id,
        _ => null,
      },
      package: switch (arguments['package']) {
        final String pkg when pkg.isNotEmpty => pkg,
        _ => null,
      },
      affected: arguments['affected'] == true,
    ),
  );

  Future<String> _answer(
    RitualTool tool,
    OpenProject project,
    Map<String, Object?> arguments,
  ) async => switch (tool) {
    RitualTool.find => _listing(
      project.index.find(_string(arguments, 'query'), kind: _kind(arguments)),
      limit: _limit(arguments),
    ),
    RitualTool.similar => _listing(
      project.index.similar(_string(arguments, 'name'), kind: _kind(arguments)),
      limit: _limit(arguments),
    ),
    RitualTool.context => _context(project, arguments),
    RitualTool.conventions => _conventions(project),
    RitualTool.skills => _skills(project, arguments),
    RitualTool.dependents => _dependents(project, _string(arguments, 'path')),
    RitualTool.contractCheck => switch (checkContractText(
      _string(arguments, 'contract'),
      project,
    ).errors) {
      [] => 'valid',
      final errors => errors.join('\n'),
    },
    RitualTool.verify => throw StateError('verify is async: see _verify'),
  };

  Future<String> _context(
    OpenProject project,
    Map<String, Object?> arguments,
  ) async {
    final matched = await skillsForProject(project);
    final skillNames = [for (final skill in matched) skill.name].join(', ');
    final markdown = buildPack(
      project,
      _string(arguments, 'goal'),
      budgetTokens: switch (arguments['budget_tokens']) {
        final int budget => budget,
        _ => defaultBudgetTokens,
      },
      skills: [
        if (skillNames.isNotEmpty)
          'Matching skills (call `ritual_skills` to read): $skillNames.',
      ],
    ).toMarkdown();
    return _hasRitualConfig(project.root) ? markdown : '$markdown\n\n$_initTip';
  }

  Future<String> _conventions(OpenProject project) async {
    final matched = await skillsForProject(project);
    final hasConfig = _hasRitualConfig(project.root);
    final config = hasConfig ? project.config : _detectedDefaultConfig(project);
    return [
      conventions(config),
      ?DesignCatalog.of(config, project.index)?.rules(),
      if (matched.isNotEmpty)
        '- Matching Dart/Flutter skills (call `ritual_skills` to read): '
            '${[for (final skill in matched) skill.name].join(', ')}.',
      if (!hasConfig) '\n$_initTip',
    ].join('\n');
  }

  Future<String> _skills(
    OpenProject project,
    Map<String, Object?> arguments,
  ) async {
    final matched = await skillsForProject(project);
    final requested = switch (arguments['name']) {
      final String name when name.isNotEmpty => name,
      _ => null,
    };
    final chosen = requested == null
        ? matched
        : matched.where((skill) => skill.name == requested).toList();
    if (chosen.isEmpty) {
      return requested == null
          ? 'No skills match this project.'
          : 'No matching skill named `$requested`. Available: '
                '${[for (final skill in matched) skill.name].join(', ')}.';
    }
    return [for (final skill in chosen) skill.body].join('\n\n---\n\n');
  }
}

bool _hasRitualConfig(Directory root) =>
    File(pathlib.join(root.path, RitualConfig.fileName)).existsSync();

RitualConfig _detectedDefaultConfig(OpenProject project) {
  final proposed = propose(project.profile, project.index);
  return RitualConfig(
    generatedGlobs: proposed.generatedGlobs,
    layers: proposed.layers,
    ui: UiConfig(
      themeFiles: proposed.themeFiles,
      surfaces: proposed.surfaces,
      designSystem: proposed.designSystem,
    ),
  );
}

CallToolResult _error(String message) =>
    CallToolResult(content: [TextContent(text: message)], isError: true);

String _string(Map<String, Object?> arguments, String key) =>
    switch (arguments[key]) {
      final String value when value.isNotEmpty => value,
      _ => throw _BadArgument('`$key` must be a non-empty string.'),
    };

int _limit(Map<String, Object?> arguments) => switch (arguments['limit']) {
  final int count when count > 0 => count,
  null => _defaultResultLimit,
  final Object other => throw _BadArgument(
    '`limit` must be a positive integer, got `$other`.',
  ),
};

SymbolKind? _kind(Map<String, Object?> arguments) =>
    switch (arguments['kind']) {
      null => null,
      final String id when SymbolKind.byId(id) != null => SymbolKind.byId(id),
      final Object other => throw _BadArgument('Unknown kind `$other`.'),
    };

String _listing(List<IndexedSymbol> symbols, {required int limit}) {
  if (symbols.isEmpty) return 'No matching symbols.';
  final shown = symbols.take(limit);
  final remaining = symbols.length - shown.length;
  return [
    for (final symbol in shown) symbol.summary,
    if (remaining > 0)
      '... and $remaining more (pass `limit` or refine your query).',
  ].join('\n');
}

String _dependents(OpenProject project, String path) {
  if (!project.index.files.containsKey(path)) {
    throw _BadArgument('`$path` is not an indexed project file.');
  }
  String section(String title, Iterable<String> paths) => [
    '$title:',
    if (paths.isEmpty) '- none',
    for (final path in paths.toList()..sort()) '- $path',
  ].join('\n');
  return '${section('Importers', project.index.importers(path))}\n'
      '${section('Tests', project.index.testsFor(path))}';
}
