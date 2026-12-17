import 'dart:io';

import 'package:glob/glob.dart';
import 'package:ritual_cli/src/gates/gate.dart';

/// G2: `dart format` on changed, non-generated Dart files. Never blocks: it fixes and reports.
class FormatGate implements Gate {
  const FormatGate();

  @override
  GateId get id => GateId.format;

  @override
  Future<GateResult> run(GateContext context) => _rewrite(
    context,
    id,
    verb: 'formatted',
    apply: (files) async => context.dart(['format', ...files]),
  );
}

/// G3: `dart fix --apply` on each changed, non-generated Dart file (the tool takes one path,
/// and running it on the project would rewrite code the change didn't touch).
class FixGate implements Gate {
  const FixGate();

  @override
  GateId get id => GateId.fix;

  @override
  Future<GateResult> run(GateContext context) => _rewrite(
    context,
    id,
    verb: 'fixed',
    apply: (files) async {
      for (final file in files) {
        await context.dart(['fix', '--apply', file]);
      }
    },
  );
}

/// Applies a rewriting tool to the changed files and reports which ones it changed, judged by
/// content rather than by parsing the tool's summary.
Future<GateResult> _rewrite(
  GateContext context,
  GateId id, {
  required String verb,
  required Future<void> Function(List<String> files) apply,
}) async {
  final generated = [
    for (final glob in context.config.generatedGlobs) Glob(glob),
  ];
  final files = [
    for (final path in context.changes.dartFiles)
      if (!generated.any((glob) => glob.matches(path))) path,
  ];
  if (files.isEmpty) {
    return GateResult(id, Verdict.skip, detail: 'no changed Dart files');
  }
  String read(String path) =>
      File('${context.root.path}/$path').readAsStringSync();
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
