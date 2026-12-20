import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/design/design_system.dart';
import 'package:ritual_cli/src/gates/layers_gate.dart';
import 'package:ritual_cli/src/gates/quality_checks.dart';
import 'package:ritual_cli/src/gates/review_gates.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/layers/layer_check.dart';
import 'package:ritual_cli/src/project.dart';

/// Categories reported by `ritual audit`.
enum DebtCategory {
  layer('layer'),
  rule('rule'),
  style('style'),
  quality('quality'),
  untestedFile('untested_file');

  const DebtCategory(this.id);

  final String id;
}

/// One existing tech-debt finding across the repository.
class DebtFinding {
  const DebtFinding({
    required this.category,
    required this.file,
    required this.code,
    required this.message,
    this.line,
  });

  final DebtCategory category;
  final String file;
  final int? line;
  final String code;
  final String message;

  String get location => line == null ? file : '$file:$line';

  Map<String, Object?> toJson() => {
    'category': category.id,
    'file': file,
    'line': ?line,
    'code': code,
    'message': message,
  };
}

/// Whole-repository tech-debt report from `ritual audit`.
class AuditReport {
  const AuditReport({required this.filesScanned, required this.findings});

  final int filesScanned;
  final List<DebtFinding> findings;

  bool get hasDebt => findings.isNotEmpty;

  Map<DebtCategory, int> get counts => {
    for (final category in DebtCategory.values)
      category: findings.where((item) => item.category == category).length,
  };

  String toText() {
    if (findings.isEmpty) {
      return 'Audit clean ($filesScanned lib/ files scanned, 0 findings).';
    }
    final summary = [
      for (final MapEntry(:key, :value) in counts.entries)
        if (value > 0) '$value ${key.id}',
    ].join(', ');
    return [
      'Audit found ${findings.length} item(s) across $filesScanned lib/ files ($summary):',
      for (final finding in findings)
        '- [${finding.category.id}] ${finding.location} ${finding.code}: ${finding.message}',
    ].join('\n');
  }

  Map<String, Object?> toJson() => {
    'files_scanned': filesScanned,
    'total': findings.length,
    'counts': {
      for (final MapEntry(:key, :value) in counts.entries) key.id: value,
    },
    'findings': [for (final finding in findings) finding.toJson()],
  };
}

const _publicKinds = {
  SymbolKind.classType,
  SymbolKind.widget,
  SymbolKind.function,
  SymbolKind.mixin,
  SymbolKind.extension,
};

/// Audits the entire project at [root] for pre-existing layer, custom-rule, style, quality,
/// and test-coverage debt (independent of git diff).
AuditReport auditProject(Directory root) {
  final project = openProject(root);
  final libFiles = [
    for (final path in project.index.files.keys)
      if (path.startsWith('lib/') && !project.parser.isGenerated(path)) path,
  ]..sort();
  final findings = <DebtFinding>[
    ..._layerDebt(project),
    ..._ruleDebt(project, libFiles),
    ..._styleAndQualityDebt(project, libFiles),
    ..._untestedFileDebt(project, libFiles),
  ];
  return AuditReport(filesScanned: libFiles.length, findings: findings);
}

List<DebtFinding> _layerDebt(OpenProject project) => [
  for (final violation in LayerMap(
    project.config.layers,
  ).violations(project.index))
    DebtFinding(
      category: DebtCategory.layer,
      file: violation.file,
      code: 'imports_${violation.importedLayer}',
      message: '$violation',
    ),
];

List<DebtFinding> _ruleDebt(OpenProject project, List<String> libFiles) {
  if (project.config.rules.isEmpty) return const [];
  return [
    for (final hit in findCustomRuleHits(
      project.root,
      libFiles,
      project.config.rules,
      (path) => _allLines(File(pathlib.join(project.root.path, path))),
    ))
      DebtFinding(
        category: DebtCategory.rule,
        file: hit.file,
        line: hit.line,
        code: hit.rule.id,
        message: '${hit.matched}: ${hit.rule.message}',
      ),
  ];
}

List<DebtFinding> _styleAndQualityDebt(
  OpenProject project,
  List<String> libFiles,
) {
  final catalog = DesignCatalog.of(project.config, project.index);
  final exempt = [
    for (final glob in [
      ...project.config.ui.themeFiles,
      ...?catalog?.system.components,
      ...?catalog?.system.tokens,
    ])
      Glob(glob),
  ];
  final hasL10n = usesLocalization(project.root, project.profile);
  final findings = <DebtFinding>[];
  for (final path in libFiles) {
    final file = File(pathlib.join(project.root.path, path));
    if (!file.existsSync()) continue;
    final content = file.readAsStringSync();
    final lines = {
      for (var index = 1; index <= content.split('\n').length; index++) index,
    };
    final unit = parseString(content: content, throwIfDiagnostics: false).unit;
    final isExempt = exempt.any((glob) => glob.matches(path));
    if (project.profile.usesFlutter && !isExempt) {
      for (final item in findStyleIssues(unit, path, lines, catalog: catalog)) {
        findings.add(
          DebtFinding(
            category: DebtCategory.style,
            file: item.file,
            line: item.line,
            code: item.issue.code,
            message: item.message,
          ),
        );
      }
    }
    for (final item in findQualityIssues(unit, path, lines, (
      profile: project.profile,
      checkL10n: hasL10n && !isExempt,
      maxBuildLines: project.config.ui.maxBuildLines,
    ))) {
      findings.add(
        DebtFinding(
          category: DebtCategory.quality,
          file: item.file,
          line: item.line,
          code: item.issue.code,
          message: item.message,
        ),
      );
    }
  }
  return findings;
}

List<DebtFinding> _untestedFileDebt(
  OpenProject project,
  List<String> libFiles,
) {
  final publicFiles = {
    for (final symbol in project.index.symbols)
      if (_publicKinds.contains(symbol.kind) && symbol.line != null)
        symbol.file,
  };
  return [
    for (final path in libFiles)
      if (publicFiles.contains(path) && project.index.testsFor(path).isEmpty)
        DebtFinding(
          category: DebtCategory.untestedFile,
          file: path,
          code: 'no_covering_tests',
          message: 'public API file has no covering tests',
        ),
  ];
}

Set<int> _allLines(File file) {
  if (!file.existsSync()) return const {};
  try {
    return {
      for (var line = 1; line <= file.readAsLinesSync().length; line++) line,
    };
  } on FileSystemException {
    return const {};
  }
}
