import 'dart:io';

import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:yaml/yaml.dart';

/// What G0 refuses, with the code that enters the failure fingerprint.
enum GuardViolation {
  generatedEdit('generated_edit'),
  outOfScope('out_of_scope'),
  newDependency('new_dependency'),
  lockfileChange('lockfile_change');

  const GuardViolation(this.code);
  final String code;
}

typedef _Finding = ({String file, GuardViolation violation, String reason});

/// G0: no hand edits to generated files, nothing outside the task's scope, and no new
/// dependencies when the task denies them.
class GuardGate implements Gate {
  const GuardGate();

  @override
  GateId get id => GateId.guard;

  @override
  Future<GateResult> run(GateContext context) async {
    final findings = [
      ..._generatedEdits(context),
      ..._outOfScope(context),
      if (context.scope?.denyNewDependencies ?? false)
        ...await _dependencyChanges(context),
    ];
    if (findings.isEmpty) return GateResult(id, Verdict.pass);
    return GateResult(
      id,
      Verdict.fail,
      detail: [
        'GATE guard FAILED (${findings.length})',
        for (final finding in findings) '- ${finding.file}: ${finding.reason}',
      ].join('\n'),
      failures: [
        for (final finding in findings)
          (gate: id, file: finding.file, code: finding.violation.code),
      ],
    );
  }
}

/// A generated file may change only with its source (`a.g.dart` ← `a.dart`), `build.yaml`, or
/// (for Serverpod generated folders) a changed `.spy.yaml`/`.spy.yml`/`_endpoint.dart`.
List<_Finding> _generatedEdits(GateContext context) {
  final generated = [
    for (final glob in context.config.generatedGlobs) Glob(glob),
  ];
  final changed = context.changes.paths;
  if (changed.contains('build.yaml')) return const [];
  final hasServerpodSource = changed.any(
    (path) =>
        path.endsWith('.spy.yaml') ||
        path.endsWith('.spy.yml') ||
        path.endsWith('_endpoint.dart'),
  );
  return [
    for (final path in changed)
      if (generated.any((glob) => glob.matches(path)) &&
          !_hasChangedSource(path, changed, hasServerpodSource))
        (
          file: path,
          violation: GuardViolation.generatedEdit,
          reason: switch (_sourceOf(path)) {
            final source? =>
              'generated file changed without its source $source; '
                  'edit the source and let codegen regenerate it',
            null =>
              'generated or tool-owned file edited directly; '
                  'edit the source instead',
          },
        ),
  ];
}

bool _hasChangedSource(
  String path,
  Set<String> changed,
  bool hasServerpodSource,
) {
  if (hasServerpodSource && path.startsWith('lib/src/generated/')) return true;
  final source = _sourceOf(path);
  return source != null && changed.contains(source);
}

/// Maps `a.g.dart` / `a.freezed.dart` to `a.dart`; returns null for single-extension or
/// extensionless files (e.g. `lib/flutter_flow/theme.dart`, `build/foo`) that have no sibling.
String? _sourceOf(String generatedPath) {
  final name = pathlib.posix.basename(generatedPath);
  final firstDot = name.indexOf('.');
  if (firstDot <= 0 || firstDot == name.lastIndexOf('.')) return null;
  return pathlib.posix.join(
    pathlib.posix.dirname(generatedPath),
    '${name.substring(0, firstDot)}.dart',
  );
}

List<_Finding> _outOfScope(GateContext context) {
  final scope = context.scope;
  if (scope == null) return const [];
  final allowed = [for (final glob in scope.allow) Glob(glob)];
  return [
    for (final path in context.changes.paths)
      if (!allowed.any((glob) => glob.matches(path)))
        (
          file: path,
          violation: GuardViolation.outOfScope,
          reason: 'outside the task scope (${scope.allow.join(', ')})',
        ),
  ];
}

Future<List<_Finding>> _dependencyChanges(GateContext context) async {
  final before = _dependencyNames(
    await readAtRef(context.root, context.changes.baseRef, 'pubspec.yaml'),
  );
  final pubspec = File('${context.root.path}/pubspec.yaml');
  final after = _dependencyNames(
    pubspec.existsSync() ? pubspec.readAsStringSync() : null,
  );
  return [
    for (final name in after.difference(before).toList()..sort())
      (
        file: 'pubspec.yaml',
        violation: GuardViolation.newDependency,
        reason:
            'new dependency `$name`; this task does not allow new dependencies',
      ),
    if (context.changes.paths.contains('pubspec.lock'))
      (
        file: 'pubspec.lock',
        violation: GuardViolation.lockfileChange,
        reason:
            'resolved versions changed; this task does not allow dependency changes',
      ),
  ];
}

Set<String> _dependencyNames(String? pubspec) {
  if (pubspec == null) return const {};
  final yaml = loadYaml(pubspec);
  if (yaml is! Map) return const {};
  return {
    for (final section in [yaml['dependencies'], yaml['dev_dependencies']])
      if (section is Map) ...section.keys.cast<String>(),
  };
}
