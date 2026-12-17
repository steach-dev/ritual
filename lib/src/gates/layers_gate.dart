import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/layers/layer_check.dart';

/// G5: no changed file may import a layer its own layer doesn't list in `may_import`.
///
/// shortcut: judges every import of a changed file, so a pre-existing violation in a touched file
/// fails too; compare with the base index if eval tasks touch such files often.
class LayersGate implements Gate {
  const LayersGate();

  @override
  GateId get id => GateId.layers;

  @override
  Future<GateResult> run(GateContext context) async {
    final layers = context.config.layers;
    if (layers.isEmpty) {
      return GateResult(id, Verdict.skip, detail: 'no layers configured');
    }
    final changed = context.changes.paths;
    final violations = [
      for (final violation in LayerMap(
        layers,
      ).violations(context.currentIndex()))
        if (changed.contains(violation.file)) violation,
    ];
    if (violations.isEmpty) return GateResult(id, Verdict.pass);
    return GateResult(
      id,
      Verdict.fail,
      detail: [
        'GATE layers FAILED (${violations.length})',
        for (final violation in violations)
          '- $violation (${violation.layer} may import: '
              '${_mayImport(context, violation.layer)})',
      ].join('\n'),
      failures: [
        for (final violation in violations)
          (
            gate: id,
            file: violation.file,
            code: 'imports_${violation.importedLayer}',
          ),
      ],
    );
  }
}

String _mayImport(GateContext context, String layer) {
  final allowed = context.config.layers
      .firstWhere((candidate) => candidate.name == layer)
      .mayImport;
  return allowed.isEmpty ? 'nothing' : allowed.join(', ');
}
