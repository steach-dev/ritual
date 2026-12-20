import 'dart:io';

import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// The project's codegen command: the configured override, else `dart_frog build` for Dart Frog
/// (its route graph is generated), `serverpod generate` for Serverpod, else build_runner when the
/// profile uses it, else null.
List<String>? codegenCommand(
  ProjectProfile profile,
  RitualConfig config,
  Toolchain toolchain,
) {
  final override = config.codegenCommand?.trim();
  if (override != null && override.isNotEmpty) {
    return _tokenizeCommand(override);
  }
  if (profile.usesDartFrog) return ['dart_frog', 'build'];
  if (profile.usesServerpod) return ['serverpod', 'generate'];
  if (!profile.usesCodegen) return null;
  return [
    ...toolchain.dart, 'run', 'build_runner', 'build', //
    '--delete-conflicting-outputs',
  ];
}

List<String> _tokenizeCommand(String command) => [
  for (final match in RegExp(
    r'''"([^"]*)"|'([^']*)'|(\S+)''',
  ).allMatches(command))
    match.group(1) ?? match.group(2) ?? match.group(3)!,
];

/// G1: reruns codegen when the change touches a file that owns or imports generated code, or
/// `build.yaml`; fails with build_runner's first error block, or when a Serverpod table model
/// changed without a new migration.
class CodegenGate implements Gate {
  const CodegenGate(this.command);

  /// From [codegenCommand]; null skips the gate.
  final List<String>? command;

  @override
  GateId get id => GateId.codegen;

  @override
  Future<GateResult> run(GateContext context) async {
    final command = this.command;
    if (command == null) {
      return GateResult(id, Verdict.skip, detail: 'project has no codegen');
    }
    if (!_touchesCodegen(context)) {
      return GateResult(id, Verdict.skip, detail: 'no change touches codegen');
    }
    final ProcessResult result;
    try {
      result = await Process.run(
        command.first,
        command.skip(1).toList(),
        workingDirectory: context.root.path,
        runInShell: needsShell(command.first),
      );
    } on ProcessException catch (error) {
      return GateResult(
        id,
        Verdict.fail,
        detail:
            'GATE codegen FAILED: could not start ${command.first} (${error.message.trim()})',
        failures: [(gate: id, file: command.first, code: _failureCode)],
      );
    }
    if (result.exitCode == 0) return _migrationCheck(context);
    final errors = _errorBlocks('${result.stdout}\n${result.stderr}');
    return GateResult(
      id,
      Verdict.fail,
      detail: [
        'GATE codegen FAILED (${command.join(' ')} exited ${result.exitCode})',
        ...errors.isEmpty
            ? _tail('${result.stdout}\n${result.stderr}')
            : [for (final error in errors) ...error.lines],
      ].join('\n'),
      failures: [
        for (final error in errors.isEmpty ? [_unknown] : errors)
          (gate: id, file: error.file, code: _failureCode),
      ],
    );
  }

  Future<GateResult> _migrationCheck(GateContext context) async {
    final models = await _unmigratedModels(context);
    if (models.isEmpty) return GateResult(id, Verdict.pass);
    return GateResult(
      id,
      Verdict.fail,
      detail: [
        'GATE codegen FAILED: table model changed without a new migration '
            '(run `serverpod create-migration`)',
        for (final model in models) '- $model',
      ].join('\n'),
      failures: [
        for (final model in models)
          (gate: id, file: model, code: 'missing_migration'),
      ],
    );
  }
}

/// A part or import directive (the URI) in a Dart file.
final _directive = RegExp(
  r'''^\s*(?:part|import)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// shortcut: directive-based trigger misses builders that scan annotations project-wide
/// (injectable's `@injectable` regenerates `*.config.dart` without a directive in the changed
/// file); add an annotation scan when a fixture needs it.
bool _touchesCodegen(GateContext context) {
  if (context.changes.paths.contains('build.yaml')) return true;
  // Serverpod models/endpoints and Flutter gen-l10n `.arb` files trigger codegen.
  if (context.changes.paths.any(
    (path) =>
        _isServerpodModel(path) ||
        path.endsWith('_endpoint.dart') ||
        path.endsWith('.arb'),
  )) {
    return true;
  }
  // Dart Frog regenerates its route graph when a route file appears or disappears.
  if (context.changes.files.any(
    (file) =>
        file.path.startsWith('routes/') && file.kind != ChangeKind.modified,
  )) {
    return true;
  }
  final generated = [
    for (final glob in context.config.generatedGlobs) Glob(glob),
  ];
  bool isGenerated(String path) => generated.any((glob) => glob.matches(path));
  final packagePrefix = 'package:${context.parser.packageName}/';
  for (final path in context.changes.dartFiles) {
    if (isGenerated(path)) continue;
    final text = File(pathlib.join(context.root.path, path)).readAsStringSync();
    for (final match in _directive.allMatches(text)) {
      final uri = match.group(1)!;
      final resolved = uri.startsWith(packagePrefix)
          ? 'lib/${uri.substring(packagePrefix.length)}'
          : uri.contains(':')
          ? null
          : pathlib.posix.normalize(
              pathlib.posix.join(pathlib.posix.dirname(path), uri),
            );
      if (resolved != null && isGenerated(resolved)) return true;
    }
  }
  return false;
}

bool _isServerpodModel(String path) =>
    path.endsWith('.spy.yaml') || path.endsWith('.spy.yml');

final _tableKey = RegExp(r'^table:', multiLine: true);

/// Changed Serverpod models that back a table, when the change adds nothing under `migrations/`.
/// shortcut: any edit to such a model asks for a migration, even a comment-only one.
Future<List<String>> _unmigratedModels(GateContext context) async {
  final migrated = context.changes.files.any(
    (file) =>
        file.kind == ChangeKind.added && file.path.startsWith('migrations/'),
  );
  if (migrated) return const [];
  return [
    for (final file in context.changes.files)
      if (_isServerpodModel(file.path) &&
          _tableKey.hasMatch(
            file.kind == ChangeKind.deleted
                ? await readAtRef(
                        context.root,
                        context.changes.baseRef,
                        file.path,
                      ) ??
                      ''
                : File(
                    pathlib.join(context.root.path, file.path),
                  ).readAsStringSync(),
          ))
        file.path,
  ];
}

/// The fingerprint code of a codegen failure (the file says where).
const _failureCode = 'codegen_failed';

typedef _ErrorBlock = ({String file, List<String> lines});

const _ErrorBlock _unknown = (file: 'build', lines: []);

/// `E <builder> on <file>:` (build_runner 2.x) or `[SEVERE] <builder> on <file>:` (1.x).
final _errorHeader = RegExp(r'^(?:E|\[SEVERE\]) \S+ on ([^:\s]+):');

/// An indented progress line such as `  0s freezed on 7 inputs`, which ends an error block.
final _progress = RegExp(r'^\s+\d+m?s ');

List<_ErrorBlock> _errorBlocks(String output) {
  final blocks = <_ErrorBlock>[];
  List<String>? current;
  for (final line in output.split('\n')) {
    if (_errorHeader.firstMatch(line) case final match?) {
      current = [line];
      blocks.add((file: match.group(1)!, lines: current));
    } else if (current != null &&
        line.startsWith(' ') &&
        !_progress.hasMatch(line)) {
      current.add(line);
    } else {
      current = null;
    }
  }
  return blocks;
}

/// The last lines of output when no error block is recognized.
List<String> _tail(String output) {
  final lines = output.trimRight().split('\n');
  return lines.sublist((lines.length - 20).clamp(0, lines.length));
}
