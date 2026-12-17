import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/yaml/yaml_doc.dart';
import 'package:yaml/yaml.dart';

enum TaskKind { feature, fix }

enum HttpMethod { get, post, put, patch, delete }

/// A widget the UI sweep must cover; [isNew] when the task creates it.
typedef UiTarget = ({String name, bool isNew});

/// A command run as criterion evidence (dart_cli projects).
class CommandProbe {
  const CommandProbe({
    required this.run,
    this.criterion,
    this.exitCode,
    this.stdoutContains,
  });

  final String run;
  final String? criterion;
  final int? exitCode;
  final String? stdoutContains;

  Map<String, Object?> toJson() => {
    'criterion': ?criterion,
    'run': run,
    'exit': ?exitCode,
    'stdout_contains': ?stdoutContains,
  };
}

/// A request sent to the started server as criterion evidence (§3.11).
class HttpProbe {
  const HttpProbe({
    required this.method,
    required this.path,
    required this.status,
    this.criterion,
    this.json,
    this.jsonSubset,
    this.bodyContains,
  });

  final HttpMethod method;
  final String path;
  final int status;
  final String? criterion;
  final Object? json;
  final Object? jsonSubset;

  /// Text the response body must include, e.g. what a server-rendered page shows.
  final String? bodyContains;

  Map<String, Object?> toJson() => {
    'criterion': ?criterion,
    'method': method.name.toUpperCase(),
    'path': path,
    'json': ?json,
    'expect': {
      'status': status,
      'json_subset': ?jsonSubset,
      'body_contains': ?bodyContains,
    },
  };
}

/// A locked task: what done means, what may change, how it is proven (ARCHITECTURE §3.5).
class Contract {
  const Contract({
    required this.id,
    required this.kind,
    required this.goal,
    this.acceptance = const [],
    this.scope = (allow: const [], denyNewDependencies: false),
    this.uiTargets = const [],
    this.probes = const [],
    this.httpProbes = const [],
    this.gates,
    this.repairRounds,
    this.notes = const [],
  });

  final String id;
  final TaskKind kind;
  final String goal;
  final List<Criterion> acceptance;
  final TaskScope scope;
  final List<UiTarget> uiTargets;
  final List<CommandProbe> probes;
  final List<HttpProbe> httpProbes;

  /// Null runs the default gates.
  final List<GateId>? gates;

  /// Null uses the project budget.
  final int? repairRounds;

  /// Reviewer feedback added by `ritual task revise`, oldest first.
  final List<String> notes;

  Contract withNote(String note) => Contract(
    id: id,
    kind: kind,
    goal: goal,
    acceptance: acceptance,
    scope: scope,
    uiTargets: uiTargets,
    probes: probes,
    httpProbes: httpProbes,
    gates: gates,
    repairRounds: repairRounds,
    notes: [...notes, note],
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'goal': goal,
    'acceptance': [
      for (final criterion in acceptance)
        {
          'id': criterion.id,
          'text': criterion.text,
          'verify': criterion.verify.id,
        },
    ],
    'scope': {
      'allow': scope.allow,
      'deny_new_dependencies': scope.denyNewDependencies,
    },
    'ui_targets': [
      for (final target in uiTargets)
        target.isNew ? {'new': target.name} : target.name,
    ],
    'probes': [for (final probe in probes) probe.toJson()],
    'http_probes': [for (final probe in httpProbes) probe.toJson()],
    'gates': gates == null ? 'default' : [for (final gate in gates!) gate.name],
    'budget': {'repair_rounds': ?repairRounds},
    'notes': notes,
  };
}

/// Renders [contract] as contract.yaml.
String contractToYaml(Contract contract) {
  final out = StringBuffer(
    '# Ritual task contract. Check it with `ritual task check ${contract.id}`.\n',
  );
  writeBlockYaml(out, contract.toJson());
  return out.toString();
}

sealed class ContractResult {
  const ContractResult();
}

final class ContractParsed extends ContractResult {
  const ContractParsed(this.contract);
  final Contract contract;
}

/// Every structural problem found, each at its path (`acceptance[1].verify`).
final class ContractInvalid extends ContractResult {
  const ContractInvalid(this.errors);
  final List<PathError> errors;
}

final _taskId = RegExp(r'^[a-z0-9][a-z0-9-]*$');

/// True for a valid task id: lowercase letters, digits and hyphens.
bool isTaskId(String id) => _taskId.hasMatch(id);

/// Where the contract of task [id] lives in the project at [root].
File contractFile(Directory root, String id) =>
    File(pathlib.join(root.path, '.ritual', 'tasks', id, 'contract.yaml'));

const _keys = {
  'id', 'kind', 'goal', 'acceptance', 'scope', 'ui_targets', 'probes', //
  'http_probes', 'gates', 'budget', 'notes',
};

/// Parses contract.yaml [text] and checks its shape (what needs the project: `checkContract`).
ContractResult parseContract(String text) {
  final Object? root;
  try {
    root = loadYaml(text);
  } on YamlException catch (error) {
    return ContractInvalid([PathError('', 'invalid YAML: ${error.message}')]);
  }
  final errors = <PathError>[];
  final node = CheckedNode(root, '', errors);
  if (!node.isMappingOf(_keys)) {
    return ContractInvalid([const PathError('', 'expected a mapping')]);
  }
  final contract = _read(node);
  return errors.isEmpty ? ContractParsed(contract) : ContractInvalid(errors);
}

Contract _read(CheckedNode node) {
  final id = node['id'].string(required: true) ?? '';
  if (id.isNotEmpty && !isTaskId(id)) {
    node['id'].fail('use lowercase letters, digits and hyphens');
  }
  final goal = node['goal'].string(required: true) ?? '';
  if (goal.trim().isEmpty && !node['goal'].isMissing) {
    node['goal'].fail('must not be empty');
  }
  return Contract(
    id: id,
    kind:
        node['kind'].choice(TaskKind.values, required: true) ??
        TaskKind.feature,
    goal: goal,
    acceptance: _acceptance(node['acceptance']),
    scope: _scope(node['scope']),
    uiTargets: [
      for (final item in node['ui_targets'].items()) ?_uiTarget(item),
    ],
    probes: [for (final item in node['probes'].items()) ?_probe(item)],
    httpProbes: [
      for (final item in node['http_probes'].items()) ?_httpProbe(item),
    ],
    gates: _gates(node['gates']),
    repairRounds: node['budget'].isMappingOf(const {'repair_rounds'})
        ? node['budget']['repair_rounds'].positiveInt()
        : null,
    notes: node['notes'].strings(),
  );
}

List<Criterion> _acceptance(CheckedNode node) {
  final items = node.items();
  if (items.isEmpty) {
    node.fail('at least one acceptance criterion is required');
  }
  final seen = <String>{};
  return [
    for (final item in items)
      if (item.isMappingOf(const {'id', 'text', 'verify'}))
        ?_criterion(item, seen),
  ];
}

Criterion? _criterion(CheckedNode item, Set<String> seen) {
  final id = item['id'].string(required: true);
  final text = item['text'].string(required: true);
  final verify = item['verify'].choice(
    CriterionCheck.values,
    label: (check) => check.id,
    required: true,
  );
  if (id != null && !seen.add(id)) {
    item['id'].fail('duplicate criterion id $id');
  }
  if (text != null && text.trim().isEmpty) {
    item['text'].fail('must not be empty');
  }
  if (id == null || text == null || verify == null) return null;
  return Criterion(id: id, text: text, verify: verify);
}

TaskScope _scope(CheckedNode node) {
  if (!node.isMappingOf(const {'allow', 'deny_new_dependencies'})) {
    node.fail('required: the path globs this task may change');
    return (allow: const [], denyNewDependencies: false);
  }
  final allow = node['allow'].strings();
  if (allow.isEmpty) {
    node['allow'].fail(
      'at least one path glob is required (an empty scope allows nothing)',
    );
  }
  return (
    allow: allow,
    denyNewDependencies: node['deny_new_dependencies'].boolean() ?? false,
  );
}

UiTarget? _uiTarget(CheckedNode item) {
  if (item.value case final String name) return (name: name, isNew: false);
  if (!item.isMappingOf(const {'new'})) {
    item.fail('expected a widget name or {new: WidgetName}');
    return null;
  }
  final name = item['new'].string(required: true);
  return name == null ? null : (name: name, isNew: true);
}

CommandProbe? _probe(CheckedNode item) {
  if (!item.isMappingOf(const {
    'criterion',
    'run',
    'exit',
    'stdout_contains',
  })) {
    item.fail('expected a probe mapping');
    return null;
  }
  final run = item['run'].string(required: true);
  if (run == null) return null;
  return CommandProbe(
    run: run,
    criterion: item['criterion'].string(),
    exitCode: item['exit'].nonNegativeInt(),
    stdoutContains: item['stdout_contains'].string(),
  );
}

HttpProbe? _httpProbe(CheckedNode item) {
  if (!item.isMappingOf(const {
    'criterion',
    'method',
    'path',
    'json',
    'expect',
  })) {
    item.fail('expected an http probe mapping');
    return null;
  }
  final method = item['method'].choice(
    HttpMethod.values,
    label: (method) => method.name.toUpperCase(),
    required: true,
  );
  final path = item['path'].string(required: true);
  if (path != null && !path.startsWith('/')) {
    item['path'].fail('must start with /');
  }
  final expect = item['expect'];
  int? status;
  if (expect.isMappingOf(const {'status', 'json_subset', 'body_contains'})) {
    status = expect['status'].positiveInt(required: true);
  } else {
    expect.fail('required: {status: …}');
  }
  if (method == null || path == null || status == null) return null;
  return HttpProbe(
    method: method,
    path: path,
    status: status,
    criterion: item['criterion'].string(),
    json: item['json'].json,
    jsonSubset: expect['json_subset'].json,
    bodyContains: expect['body_contains'].string(),
  );
}

List<GateId>? _gates(CheckedNode node) {
  if (node.isMissing || node.value == 'default') return null;
  return [
    for (final item in node.items())
      ?item.choice(GateId.values, required: true),
  ];
}
