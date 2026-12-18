import 'dart:io';

import 'package:dart_mcp/server.dart';
import 'package:ritual_cli/src/context/context_pack.dart';
import 'package:ritual_cli/src/contract/contract_check.dart';
import 'package:ritual_cli/src/design/design_system.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/verify/verify.dart';
import 'package:ritual_cli/src/version.dart';

/// The tools `ritual mcp` serves (ARCHITECTURE §3.10).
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
    'A budgeted context pack for a free-text `goal`: project rules, related files, '
        'the APIs they use, and existing symbols to reuse.',
  ),
  conventions(
    'ritual_conventions',
    "The project's rules from ritual.yaml: generated files, layers, tests, chosen frameworks.",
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
    'Run the verification gates on the working tree against git ref `base` (default HEAD), '
        'with task `task_id`\'s contract when given: the gate table and what to fix.',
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
      context => ObjectSchema(
        properties: {
          'goal': Schema.string(description: 'What the change should achieve.'),
          'budget_tokens': Schema.int(
            description:
                'Approximate size limit (default $defaultBudgetTokens).',
          ),
        },
        required: ['goal'],
      ),
      conventions => ObjectSchema(),
      verify => ObjectSchema(
        properties: {
          'base': Schema.string(description: 'Git ref (default HEAD).'),
          'task_id': Schema.string(description: 'Task id with a contract.'),
        },
      ),
      contractCheck => ObjectSchema(
        properties: {
          'contract': Schema.string(description: 'The contract.yaml text.'),
        },
        required: ['contract'],
      ),
      dependents => ObjectSchema(
        properties: {
          'path': Schema.string(
            description: 'Project-relative file path, e.g. lib/a.dart.',
          ),
        },
        required: ['path'],
      ),
    },
  );
}

ObjectSchema _queryWithKind(String key, String description) => ObjectSchema(
  properties: {
    key: Schema.string(description: description),
    'kind': Schema.string(
      description:
          'Only this kind: ${[for (final kind in SymbolKind.values) kind.id].join(', ')}.',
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
/// refreshes the index first (incremental), so answers match the files on disk.
base class RitualMcpServer extends MCPServer with ToolsSupport {
  RitualMcpServer(super.channel, {required this.root})
    : super.fromStreamChannel(
        implementation: Implementation(name: 'ritual', version: ritualVersion),
        instructions:
            'Ritual knows this Dart/Flutter project: search its symbols before writing '
            'new ones, and read ritual_conventions before changing code.',
      ) {
    for (final tool in RitualTool.values) {
      registerTool(tool.definition, (request) => _call(tool, request));
    }
  }

  final Directory root;

  Future<CallToolResult> _call(RitualTool tool, CallToolRequest request) async {
    final arguments = request.arguments ?? const <String, Object?>{};
    try {
      if (tool == RitualTool.verify) {
        final report = await _verify(arguments);
        return CallToolResult(
          content: [TextContent(text: report.toText())],
          structuredContent: report.toJson(),
        );
      }
      return CallToolResult(
        content: [
          TextContent(text: _answer(tool, openProject(root), arguments)),
        ],
      );
    } on ProjectUnavailable catch (error) {
      return _error(error.message);
    } on _BadArgument catch (error) {
      return _error(error.message);
    }
  }

  Future<VerifyReport> _verify(Map<String, Object?> arguments) => verify(
    root,
    base: switch (arguments['base']) {
      final String base when base.isNotEmpty => base,
      _ => 'HEAD',
    },
    taskId: switch (arguments['task_id']) {
      final String id when id.isNotEmpty => id,
      _ => null,
    },
  );

  String _answer(
    RitualTool tool,
    OpenProject project,
    Map<String, Object?> arguments,
  ) => switch (tool) {
    RitualTool.find => _listing(
      project.index.find(_string(arguments, 'query'), kind: _kind(arguments)),
    ),
    RitualTool.similar => _listing(
      project.index.similar(_string(arguments, 'name'), kind: _kind(arguments)),
    ),
    RitualTool.context => buildPack(
      project,
      _string(arguments, 'goal'),
      budgetTokens: switch (arguments['budget_tokens']) {
        final int budget => budget,
        _ => defaultBudgetTokens,
      },
    ).toMarkdown(),
    RitualTool.conventions => [
      conventions(project.config),
      ?DesignCatalog.of(project.config, project.index)?.rules(),
    ].join('\n'),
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
}

CallToolResult _error(String message) =>
    CallToolResult(content: [TextContent(text: message)], isError: true);

String _string(Map<String, Object?> arguments, String key) =>
    switch (arguments[key]) {
      final String value when value.isNotEmpty => value,
      _ => throw _BadArgument('`$key` must be a non-empty string.'),
    };

SymbolKind? _kind(Map<String, Object?> arguments) =>
    switch (arguments['kind']) {
      null => null,
      final String id when SymbolKind.byId(id) != null => SymbolKind.byId(id),
      final Object other => throw _BadArgument('Unknown kind `$other`.'),
    };

String _listing(List<IndexedSymbol> symbols) => symbols.isEmpty
    ? 'No matching symbols.'
    : [for (final symbol in symbols) symbol.summary].join('\n');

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
