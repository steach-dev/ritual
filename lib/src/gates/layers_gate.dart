import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/layers/layer_check.dart';

typedef RuleHit = ({String file, int line, CustomRule rule, String matched});

/// G5: enforces `layers` import boundaries and declarative custom `rules:` (`forbid_import`
/// and `forbid_call`) on changed files.
class LayersGate implements Gate {
  const LayersGate();

  @override
  GateId get id => GateId.layers;

  @override
  Future<GateResult> run(GateContext context) async {
    final layers = context.config.layers;
    final rules = context.config.rules;
    if (layers.isEmpty && rules.isEmpty) {
      return GateResult(
        id,
        Verdict.skip,
        detail: 'no layers or rules configured',
      );
    }
    final changed = context.changes.paths;
    final violations = [
      for (final violation in LayerMap(
        layers,
      ).violations(context.currentIndex()))
        if (changed.contains(violation.file)) violation,
    ];
    final ruleHits = _customHits(context, rules);
    if (violations.isEmpty && ruleHits.isEmpty) {
      return GateResult(id, Verdict.pass);
    }
    return _layersResult(context, violations, ruleHits);
  }
}

List<RuleHit> _customHits(GateContext context, List<CustomRule> rules) =>
    rules.isEmpty
    ? const []
    : findCustomRuleHits(
        context.root,
        [
          for (final path in context.changes.dartFiles)
            if (!context.parser.isGenerated(path)) path,
        ],
        rules,
        context.changes.addedLines,
      );

GateResult _layersResult(
  GateContext context,
  List<LayerViolation> violations,
  List<RuleHit> ruleHits,
) {
  final blocking =
      violations.isNotEmpty ||
      ruleHits.any((hit) => hit.rule.severity == RuleSeverity.error);
  final total = violations.length + ruleHits.length;
  return GateResult(
    GateId.layers,
    blocking ? Verdict.fail : Verdict.warn,
    detail: [
      'GATE layers ${blocking ? 'FAILED' : 'WARNING'} ($total)',
      for (final violation in violations)
        '- $violation (${violation.layer} may import: '
            '${_mayImport(context, violation.layer)})',
      for (final hit in ruleHits)
        '- ${hit.file}:${hit.line} [${hit.rule.id}] ${hit.matched}: '
            '${hit.rule.message}',
    ].join('\n'),
    failures: [
      for (final violation in violations)
        (
          gate: GateId.layers,
          file: violation.file,
          code: 'imports_${violation.importedLayer}',
        ),
      for (final hit in ruleHits)
        if (hit.rule.severity == RuleSeverity.error)
          (gate: GateId.layers, file: hit.file, code: 'rule_${hit.rule.id}'),
    ],
  );
}

/// Evaluates declarative custom [rules] via AST across [files] under [root].
List<RuleHit> findCustomRuleHits(
  Directory root,
  List<String> files,
  List<CustomRule> rules,
  Set<int> Function(String path) linesFor,
) {
  final compiled = [
    for (final rule in rules)
      (
        rule: rule,
        paths: [for (final glob in rule.paths) Glob(glob)],
        exclude: [for (final glob in rule.exclude) Glob(glob)],
        imports: [for (final glob in rule.forbidImport) Glob(glob)],
        calls: rule.forbidCall.toSet(),
      ),
  ];
  final hits = <RuleHit>[];
  for (final path in files) {
    final active = [
      for (final entry in compiled)
        if (entry.paths.any((glob) => glob.matches(path)) &&
            !entry.exclude.any((glob) => glob.matches(path)))
          entry,
    ];
    if (active.isEmpty) continue;
    final file = File(pathlib.join(root.path, path));
    if (!file.existsSync()) continue;
    final unit = parseString(
      content: file.readAsStringSync(),
      throwIfDiagnostics: false,
    ).unit;
    final added = linesFor(path);
    for (final entry in active) {
      final visitor = _CustomRuleVisitor(
        unit: unit,
        path: path,
        rule: entry.rule,
        forbiddenImports: entry.imports,
        forbiddenCalls: entry.calls,
        addedLines: added,
      );
      unit.accept(visitor);
      hits.addAll(visitor.hits);
    }
  }
  return hits;
}

class _CustomRuleVisitor extends RecursiveAstVisitor<void> {
  _CustomRuleVisitor({
    required this.unit,
    required this.path,
    required this.rule,
    required this.forbiddenImports,
    required this.forbiddenCalls,
    required this.addedLines,
  });

  final CompilationUnit unit;
  final String path;
  final CustomRule rule;
  final List<Glob> forbiddenImports;
  final Set<String> forbiddenCalls;
  final Set<int> addedLines;
  final hits = <RuleHit>[];

  int _line(int offset) => unit.lineInfo.getLocation(offset).lineNumber;

  @override
  void visitImportDirective(ImportDirective node) {
    final uri = node.uri.stringValue;
    if (uri != null &&
        forbiddenImports.any(
          (glob) => glob.pattern == uri || glob.matches(uri),
        )) {
      hits.add((
        file: path,
        line: _line(node.offset),
        rule: rule,
        matched: "import '$uri'",
      ));
    }
    super.visitImportDirective(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (forbiddenCalls.isNotEmpty) {
      final name = switch (node.target) {
        null => node.methodName.name,
        SimpleIdentifier(:final name) => '$name.${node.methodName.name}',
        _ => null,
      };
      if (name != null && forbiddenCalls.contains(name)) {
        final line = _line(node.offset);
        if (addedLines.contains(line)) {
          hits.add((file: path, line: line, rule: rule, matched: '$name(...)'));
        }
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (forbiddenCalls.isNotEmpty) {
      final type = node.constructorName.type.name.lexeme;
      final ctor = node.constructorName.name?.name;
      final full = ctor == null ? type : '$type.$ctor';
      if (forbiddenCalls.contains(full) || forbiddenCalls.contains(type)) {
        final line = _line(node.offset);
        if (addedLines.contains(line)) {
          hits.add((file: path, line: line, rule: rule, matched: '$full(...)'));
        }
      }
    }
    super.visitInstanceCreationExpression(node);
  }
}

String _mayImport(GateContext context, String layer) {
  final allowed = context.config.layers
      .firstWhere((candidate) => candidate.name == layer)
      .mayImport;
  return allowed.isEmpty ? 'nothing' : allowed.join(', ');
}
