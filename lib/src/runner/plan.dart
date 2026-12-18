import 'dart:io';

import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/runner/runner.dart';

/// A symbol the plan reuses instead of writing anew.
typedef PlanReuse = ({String symbol, String file});

/// A test the plan will add as evidence for a criterion.
typedef PlanTest = ({String criterion, String file, String name});

/// The planner's answer (ARCHITECTURE §4.3). Structure is checked here; scope, symbol and
/// criterion checks against the project come with the orchestrator.
class Plan {
  const Plan({
    required this.steps,
    required this.filesToChange,
    required this.filesToCreate,
    required this.reuse,
    required this.tests,
    required this.risks,
  });

  final List<String> steps;
  final List<String> filesToChange;
  final List<String> filesToCreate;
  final List<PlanReuse> reuse;
  final List<PlanTest> tests;
  final List<String> risks;
}

const _strings = {
  'type': 'array',
  'items': {'type': 'string'},
};

Map<String, Object?> _objects(List<String> keys) => {
  'type': 'array',
  'items': {
    'type': 'object',
    'required': keys,
    'additionalProperties': false,
    'properties': {
      for (final key in keys) key: {'type': 'string'},
    },
  },
};

/// The JSON schema passed to the planner (`--json-schema`).
final planSchema = <String, Object?>{
  'type': 'object',
  'required': _planKeys,
  'additionalProperties': false,
  'properties': {
    'steps': _strings,
    'files_to_change': _strings,
    'files_to_create': _strings,
    'reuse': _objects(['symbol', 'file']),
    'tests': _objects(['criterion', 'file', 'name']),
    'risks': _strings,
  },
};

const _planKeys = [
  'steps', 'files_to_change', 'files_to_create', 'reuse', 'tests', 'risks', //
];

/// The plan in [json], or every way it breaks [planSchema] (one message per path).
({Plan? plan, List<String> errors}) parsePlan(Object? json) {
  if (json is! Map<String, Object?>) {
    return (plan: null, errors: ['plan: not a JSON object']);
  }
  final errors = [
    for (final key in json.keys)
      if (!_planKeys.contains(key)) '$key: unknown field',
    for (final key in _planKeys)
      if (!json.containsKey(key)) '$key: missing',
  ];
  List<String> strings(String key) =>
      _list(json[key], key, errors, (item, path) {
        if (item is String) return item;
        errors.add('$path: not a string');
        return null;
      });
  List<Map<String, String>> objects(String key, List<String> fields) =>
      _list(json[key], key, errors, (item, path) {
        final fieldsOf = {
          for (final field in fields)
            if (item is Map && item[field] is String)
              field: item[field] as String,
        };
        if (fieldsOf.length == fields.length) return fieldsOf;
        errors.add('$path: needs string fields ${fields.join(', ')}');
        return null;
      });
  final plan = Plan(
    steps: strings('steps'),
    filesToChange: strings('files_to_change'),
    filesToCreate: strings('files_to_create'),
    reuse: [
      for (final item in objects('reuse', ['symbol', 'file']))
        (symbol: item['symbol']!, file: item['file']!),
    ],
    tests: [
      for (final item in objects('tests', ['criterion', 'file', 'name']))
        (
          criterion: item['criterion']!,
          file: item['file']!,
          name: item['name']!,
        ),
    ],
    risks: strings('risks'),
  );
  return (plan: errors.isEmpty ? plan : null, errors: errors);
}

List<T> _list<T>(
  Object? value,
  String key,
  List<String> errors,
  T? Function(Object? item, String path) read,
) {
  if (value == null) return const [];
  if (value is! List) {
    errors.add('$key: not a list');
    return const [];
  }
  return [
    for (final (index, item) in value.indexed) ?read(item, '$key[$index]'),
  ];
}

/// The planner's role: read-only, plan against the contract and the existing code.
const plannerRole = '''
You are the planner in Ritual, a harness that runs coding agents on Dart and Flutter tasks.
Read the contract and the context pack, inspect the project with the read-only tools, and return
a plan as structured output. Do not edit files.
- Reuse what the project already has: list each reused symbol with its file.
- Every acceptance criterion verified by widget_test or unit_test needs a test whose name starts
  with the criterion id ("A1: ...").
- Change only files the contract scope allows; list new files separately.
- Steps are short imperative sentences in order; risks name what could go wrong.''';

/// The plan-stage request for [contract] with its context pack, limited by [budget]: the spend
/// cap and the run time left.
StageRequest planRequest({
  required Contract contract,
  required String pack,
  required Directory workingDirectory,
  required ({double usd, Duration? time}) budget,
  List<McpServer> mcpServers = const [],
}) => StageRequest(
  stage: Stage.plan,
  prompt: '# Contract\n\n```yaml\n${contractToYaml(contract)}```\n\n$pack',
  role: plannerRole,
  workingDirectory: workingDirectory,
  budgetUsd: budget.usd,
  timeLimit: budget.time,
  outputSchema: planSchema,
  mcpServers: mcpServers,
);
