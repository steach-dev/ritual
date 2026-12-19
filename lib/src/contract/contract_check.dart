import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/yaml/yaml_doc.dart';

/// Glob characters: a scope glob's folder is the part before the first segment holding one.
final _wildcard = RegExp(r'[*?\[{]');

/// Parses and checks contract [text] against [project]: the contract (null when its shape is
/// wrong) and every problem found.
({Contract? contract, List<PathError> errors}) checkContractText(
  String text,
  OpenProject project,
) => switch (parseContract(text)) {
  ContractInvalid(:final errors) => (contract: null, errors: errors),
  ContractParsed(:final contract) => (
    contract: contract,
    errors: checkContract(contract, project),
  ),
};

/// What `parseContract` can't see: whether each criterion can be proven in this project, and
/// whether the scope and UI targets name things that exist (ARCHITECTURE §3.5).
List<PathError> checkContract(Contract contract, OpenProject project) => [
  ..._untestable(contract, project.profile),
  ..._danglingProbes(contract),
  for (final (index, glob) in contract.scope.allow.indexed)
    if (!_pointsAtSomething(project.root, glob))
      PathError(
        'scope.allow[$index]',
        '$glob matches no existing folder or file',
      ),
  ..._uiTargets(contract, project),
];

/// At most a third of the criteria may rely on review alone.
const _maxReviewShare = 3;

List<PathError> _untestable(Contract contract, ProjectProfile profile) {
  final review = contract.acceptance
      .where((criterion) => criterion.verify == CriterionCheck.review)
      .length;
  return [
    if (review * _maxReviewShare > contract.acceptance.length)
      PathError(
        'acceptance',
        '$review of ${contract.acceptance.length} criteria are review-only; at most a '
            'third may be: give the others a test or probe',
      ),
    for (final (index, criterion) in contract.acceptance.indexed)
      if (_unprovable(criterion, contract, profile) case final reason?)
        PathError('acceptance[$index].verify', reason),
  ];
}

String? _unprovable(
  Criterion criterion,
  Contract contract,
  ProjectProfile profile,
) => switch (criterion.verify) {
  CriterionCheck.widgetTest when !profile.usesFlutter =>
    'widget_test needs a Flutter project; use unit_test',
  CriterionCheck.probe
      when !contract.probes.any((probe) => probe.criterion == criterion.id) =>
    'probe, but no probes entry names ${criterion.id}',
  CriterionCheck.httpProbe
      when profile.kind != ProjectKind.dartServer && !profile.usesJaspr =>
    'http_probe needs a server or Jaspr project',
  CriterionCheck.httpProbe
      when !contract.httpProbes.any(
        (probe) => probe.criterion == criterion.id,
      ) =>
    'http_probe, but no http_probes entry names ${criterion.id}',
  _ => null,
};

List<PathError> _danglingProbes(Contract contract) {
  final ids = {for (final criterion in contract.acceptance) criterion.id};
  String unknown(String id) => 'names unknown criterion $id';
  return [
    for (final (index, probe) in contract.probes.indexed)
      if (probe.criterion case final id? when !ids.contains(id))
        PathError('probes[$index].criterion', unknown(id)),
    for (final (index, probe) in contract.httpProbes.indexed)
      if (probe.criterion case final id? when !ids.contains(id))
        PathError('http_probes[$index].criterion', unknown(id)),
  ];
}

/// True when the folder (or file) before [glob]'s first wildcard exists, or its immediate
/// parent exists (allowing a new feature folder under an existing parent such as `lib/features`).
bool _pointsAtSomething(Directory root, String glob) {
  final fixed = pathlib.posix
      .split(glob)
      .takeWhile((segment) => !_wildcard.hasMatch(segment))
      .toList();
  if (fixed.isEmpty) return true;
  final path = pathlib.joinAll([root.path, ...fixed]);
  if (FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound) {
    return true;
  }
  if (fixed.length < 2) return false;
  final parent = pathlib.joinAll([
    root.path,
    ...fixed.sublist(0, fixed.length - 1),
  ]);
  return FileSystemEntity.typeSync(parent) == FileSystemEntityType.directory;
}

List<PathError> _uiTargets(Contract contract, OpenProject project) {
  if (contract.uiTargets.isEmpty) return const [];
  if (!project.profile.usesFlutter) {
    return const [
      PathError('ui_targets', 'only Flutter projects have UI targets'),
    ];
  }
  final widgets = {
    for (final symbol in project.index.symbols)
      if (symbol.kind == SymbolKind.widget) symbol.name,
  };
  return [
    for (final (index, target) in contract.uiTargets.indexed)
      if (!target.isNew && !widgets.contains(target.name))
        PathError(
          'ui_targets[$index]',
          'no widget named ${target.name}; mark a widget the task creates as '
              '{new: ${target.name}}',
        ),
  ];
}
