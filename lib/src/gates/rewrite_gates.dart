import 'dart:io';

import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/enforcement.dart';
import 'package:ritual_cli/src/gates/gate.dart';

/// G2: `dart format` on changed, non-generated Dart files. Read-only unless `context.fix` is set.
class FormatGate implements Gate {
  const FormatGate();

  @override
  GateId get id => GateId.format;

  @override
  Future<GateResult> run(GateContext context) async {
    final level = context.config.enforcement.levelFor(EnforcedCheck.format);
    if (level == EnforcementLevel.off && !context.fix) {
      return GateResult(id, Verdict.skip, detail: 'disabled by enforce');
    }
    final files = _targetFiles(context);
    if (files.isEmpty) {
      return GateResult(id, Verdict.skip, detail: 'no changed Dart files');
    }
    if (!context.fix) return _checkFormat(context, files, level);
    return _applyRewrite(
      context,
      id,
      files,
      verb: 'formatted',
      apply: (targets) async => context.dart(['format', ...targets]),
    );
  }

  Future<GateResult> _checkFormat(
    GateContext context,
    List<String> files,
    EnforcementLevel level,
  ) async {
    final result = await context.dart([
      'format', '--output=none', '--set-exit-if-changed', ...files, //
    ]);
    if (result.exitCode == 0) return GateResult(id, Verdict.pass);
    final unformatted = [
      for (final line in '${result.stdout}'.split('\n'))
        if (line.startsWith('Changed '))
          line.substring('Changed '.length).trim(),
    ];
    final names = unformatted.isEmpty ? files : unformatted;
    final blocking = level == EnforcementLevel.block;
    return GateResult(
      id,
      blocking ? Verdict.fail : Verdict.warn,
      detail:
          'needs formatting: ${names.join(', ')} (run `ritual verify --fix`)',
      failures: [
        if (blocking)
          for (final file in names) (gate: id, file: file, code: 'unformatted'),
      ],
    );
  }
}

/// G3: `dart fix` on changed, non-generated Dart files. Runs a single `--dry-run` check first,
/// and applies only when `context.fix` is set.
class FixGate implements Gate {
  const FixGate();

  @override
  GateId get id => GateId.fix;

  @override
  Future<GateResult> run(GateContext context) async {
    final files = _targetFiles(context);
    if (files.isEmpty) {
      return GateResult(id, Verdict.skip, detail: 'no changed Dart files');
    }
    if (context.affected && !context.fix) {
      return GateResult(id, Verdict.skip, detail: 'skipped in --affected mode');
    }
    final fixable = await _fixableFiles(context, files);
    if (fixable.isEmpty) return GateResult(id, Verdict.pass);
    if (!context.fix) {
      return GateResult(
        id,
        Verdict.warn,
        detail:
            'needs dart fix: ${fixable.join(', ')} (run `ritual verify --fix`)',
      );
    }
    return _applyRewrite(
      context,
      id,
      fixable,
      verb: 'fixed',
      apply: (targets) async {
        for (final file in targets) {
          await context.dart(['fix', '--apply', file]);
        }
      },
    );
  }

  Future<List<String>> _fixableFiles(
    GateContext context,
    List<String> files,
  ) async {
    final single = files.length == 1;
    final result = await context.dart([
      'fix', '--dry-run', single ? files.first : '.', //
    ]);
    final output = '${result.stdout}\n${result.stderr}';
    if (output.contains('Nothing to fix!')) return const [];
    if (single) return output.contains('proposed fix') ? files : const [];
    final normalized = {
      for (final path in files) pathlib.posix.normalize(path),
    };
    return {
      for (final line in output.split('\n')) ?_fixablePath(line, normalized),
    }.toList()..sort();
  }
}

String? _fixablePath(String line, Set<String> targets) {
  final trimmed = line.trim();
  if (trimmed.isEmpty || line.startsWith('  ')) return null;
  final candidate = pathlib.posix.normalize(trimmed.replaceAll('\\', '/'));
  return targets.contains(candidate) ? candidate : null;
}

List<String> _targetFiles(GateContext context) {
  final generated = [
    for (final glob in context.config.generatedGlobs) Glob(glob),
  ];
  return [
    for (final path in context.changes.dartFiles)
      if (!generated.any((glob) => glob.matches(path))) path,
  ];
}

Future<GateResult> _applyRewrite(
  GateContext context,
  GateId id,
  List<String> files, {
  required String verb,
  required Future<void> Function(List<String> files) apply,
}) async {
  String read(String path) =>
      File(pathlib.join(context.root.path, path)).readAsStringSync();
  final before = {for (final path in files) path: read(path)};
  await apply(files);
  final rewritten = [
    for (final path in files)
      if (read(path) != before[path]) path,
  ];
  return rewritten.isEmpty
      ? GateResult(id, Verdict.pass)
      : GateResult(id, Verdict.warn, detail: '$verb ${rewritten.join(', ')}');
}
