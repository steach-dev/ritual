import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/enforcement.dart';
import 'package:ritual_cli/src/design/design_system.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/quality_checks.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/index/project_index.dart';

/// Kinds of new declaration G10 compares against existing code.
const _reusable = {
  SymbolKind.classType,
  SymbolKind.widget,
  SymbolKind.function,
  SymbolKind.mixin,
  SymbolKind.extension,
};

/// Similar symbols listed per new declaration, at most this many.
const _maxMatches = 3;

/// G10: a new public declaration that looks like something the project already has (or that
/// rebuilds what a design-system component wraps) is reported for one repair round, never blocks.
class ReuseGate implements Gate {
  const ReuseGate(this.catalog);

  /// The project's design system: its components rank first.
  final DesignCatalog? catalog;

  @override
  GateId get id => GateId.reuse;

  @override
  Future<GateResult> run(GateContext context) async {
    final level = context.config.enforcement.levelFor(EnforcedCheck.reuse);
    if (level == EnforcementLevel.off) {
      return GateResult(id, Verdict.skip, detail: 'disabled by enforce');
    }
    final index = context.currentIndex();
    final added = await newPublicDeclarations(context, index);
    final addedNames = {for (final symbol in added) symbol.name};
    final flagged = [
      for (final symbol in added)
        if (_lookalikes(symbol, index, addedNames) case final matches
            when matches.isNotEmpty)
          (symbol: symbol, matches: matches),
    ];
    if (flagged.isEmpty) return GateResult(id, Verdict.pass);
    return GateResult(
      id,
      level == EnforcementLevel.block ? Verdict.fail : Verdict.warn,
      detail: [
        'GATE reuse: reuse or extend these instead of adding near-duplicates',
        for (final (:symbol, :matches) in flagged)
          '- ${symbol.name} (${symbol.location}) is like: ${matches.join(', ')}',
      ].join('\n'),
      failures: [
        for (final (:symbol, matches: _) in flagged)
          (gate: id, file: symbol.file, code: symbol.name),
      ],
    );
  }

  List<String> _lookalikes(
    IndexedSymbol symbol,
    ProjectIndex index,
    Set<String> addedNames,
  ) {
    final components = {
      for (final component in catalog?.components ?? const <IndexedSymbol>[])
        component.name,
    };
    final wrapper = catalog?.wrapMap[symbol.builds];
    final similar =
        [
          for (final match in index.similar(symbol.name))
            if (!addedNames.contains(match.name)) match,
        ]..sort(
          (left, right) => _rank(components, left) - _rank(components, right),
        );
    return [
      if (wrapper != null && wrapper != symbol.name)
        '$wrapper (design system; already wraps ${symbol.builds})',
      for (final match in similar.take(_maxMatches))
        if (match.name != wrapper) '${match.name} (${match.location})',
    ];
  }
}

int _rank(Set<String> components, IndexedSymbol symbol) =>
    components.contains(symbol.name) ? 0 : 1;

/// Public declarations in changed non-generated `lib/` files that the base commit lacks.
Future<List<IndexedSymbol>> newPublicDeclarations(
  GateContext context,
  ProjectIndex index,
) async {
  final added = <IndexedSymbol>[];
  for (final path in _ownCode(context, context.changes.dartFiles)) {
    final before = await readAtRef(context.root, context.changes.baseRef, path);
    final existing = before == null
        ? const <String>{}
        : {
            for (final symbol in context.parser.parse(path, before).symbols)
              symbol.name,
          };
    added.addAll([
      for (final symbol in index.symbols)
        if (symbol.file == path &&
            symbol.line != null &&
            _reusable.contains(symbol.kind) &&
            !existing.contains(symbol.name))
          symbol,
    ]);
  }
  return added;
}

/// Changed, non-generated files under `lib/`.
Iterable<String> _ownCode(GateContext context, List<String> files) =>
    files.where(
      (path) => path.startsWith('lib/') && !context.parser.isGenerated(path),
    );

/// What G11 reports, with its fingerprint code.
enum StyleIssue {
  literalColor('literal_color', EnforcedCheck.style),
  literalFontSize('literal_font_size', EnforcedCheck.style),
  rawWidget('raw_widget', EnforcedCheck.rawWidget);

  const StyleIssue(this.code, this.check);
  final String code;
  final EnforcedCheck check;
}

typedef _Finding = ({
  String file,
  int line,
  String code,
  String message,
  EnforcementLevel level,
});

/// G11: Flutter style rules (colors, text sizes, design-system wrappers) plus diff-scoped
/// AST quality checks (controller disposal, build hygiene, Riverpod callbacks, l10n, empty catch).
class StyleGate implements Gate {
  const StyleGate(this.profile, this.catalog);

  final ProjectProfile profile;
  final DesignCatalog? catalog;

  @override
  GateId get id => GateId.style;

  @override
  Future<GateResult> run(GateContext context) async {
    final exempt = [
      for (final glob in [
        ...context.config.ui.themeFiles,
        ...?catalog?.system.components,
        ...?catalog?.system.tokens,
      ])
        Glob(glob),
    ];
    final hasL10n = usesLocalization(context.root, profile);
    final findings = [
      for (final path in _ownCode(context, context.changes.dartFiles))
        ..._findings(
          context,
          path,
          exemptFromStyle: exempt.any((glob) => glob.matches(path)),
          hasL10n: hasL10n,
        ),
    ];
    if (findings.isEmpty) {
      return profile.usesFlutter
          ? GateResult(id, Verdict.pass)
          : GateResult(id, Verdict.skip, detail: 'not a Flutter project');
    }
    final blocking = findings.any(
      (finding) => finding.level == EnforcementLevel.block,
    );
    return GateResult(
      id,
      blocking ? Verdict.fail : Verdict.warn,
      detail: [
        'GATE style${blocking ? ' FAILED' : ''}: ${findings.length} finding(s)',
        for (final finding in findings)
          '- ${finding.file}:${finding.line} ${finding.code}: ${finding.message}',
      ].join('\n'),
      failures: [
        for (final finding in findings)
          if (finding.level == EnforcementLevel.block)
            (gate: id, file: finding.file, code: finding.code),
      ],
    );
  }

  List<_Finding> _findings(
    GateContext context,
    String path, {
    required bool exemptFromStyle,
    required bool hasL10n,
  }) {
    final content = File(
      pathlib.join(context.root.path, path),
    ).readAsStringSync();
    final unit = parseString(content: content, throwIfDiagnostics: false).unit;
    final added = context.changes.addedLines(path);
    final enforce = context.config.enforcement;
    final found = <_Finding>[];
    if (profile.usesFlutter && !exemptFromStyle) {
      final visitor = _StyleVisitor(
        _colorAdvice(),
        catalog?.wrapMap ?? const {},
      );
      unit.accept(visitor);
      for (final (:offset, :issue, :message) in visitor.found) {
        final level = enforce.levelFor(issue.check);
        if (level == EnforcementLevel.off) continue;
        final line = unit.lineInfo.getLocation(offset).lineNumber;
        if (added.contains(line)) {
          found.add((
            file: path,
            line: line,
            code: issue.code,
            message: message,
            level: level,
          ));
        }
      }
    }
    for (final finding in findQualityIssues(unit, path, added, (
      profile: profile,
      checkL10n: hasL10n && !exemptFromStyle,
      maxBuildLines: context.config.ui.maxBuildLines,
    ))) {
      final level = enforce.levelFor(finding.issue.check);
      if (level == EnforcementLevel.off) continue;
      found.add((
        file: finding.file,
        line: finding.line,
        code: finding.issue.code,
        message: finding.message,
        level: level,
      ));
    }
    return found;
  }

  String _colorAdvice() {
    final tokens = catalog?.tokens ?? const <IndexedSymbol>[];
    if (catalog?.system.package == 'mix') {
      return 'use a Mix token${tokens.isEmpty ? '' : ' (${tokens.first.name}())'}';
    }
    if (tokens.isNotEmpty) {
      return 'use the design-system tokens (${tokens.map((token) => token.name).join(', ')})';
    }
    return 'use Theme.of(context).colorScheme';
  }
}

/// Collects Flutter style issues (literal colors, font sizes, raw design-system widgets)
/// on [lines] of [unit].
List<({String file, int line, StyleIssue issue, String message})>
findStyleIssues(
  CompilationUnit unit,
  String path,
  Set<int> lines, {
  DesignCatalog? catalog,
}) {
  final visitor = _StyleVisitor(
    _colorAdviceFor(catalog),
    catalog?.wrapMap ?? const {},
  );
  unit.accept(visitor);
  return [
    for (final (:offset, :issue, :message) in visitor.found)
      if (unit.lineInfo.getLocation(offset).lineNumber case final line
          when lines.contains(line))
        (file: path, line: line, issue: issue, message: message),
  ];
}

String _colorAdviceFor(DesignCatalog? catalog) {
  final tokens = catalog?.tokens ?? const <IndexedSymbol>[];
  if (catalog?.system.package == 'mix') {
    return 'use a Mix token${tokens.isEmpty ? '' : ' (${tokens.first.name}())'}';
  }
  if (tokens.isNotEmpty) {
    return 'use the design-system tokens (${tokens.map((token) => token.name).join(', ')})';
  }
  return 'use Theme.of(context).colorScheme';
}

/// Neutral `Colors.*` constants that are layout/transparent primitives rather than brand palette.
const _allowedColorConstants = {'transparent', 'white', 'black'};

/// Static `Color.*` methods that construct literal colors (excluding `lerp`, `alphaBlend`, etc.).
const _literalColorConstructors = {'fromARGB', 'fromRGBO', 'from'};

/// Collects literal colors and font sizes, and widgets a design-system component wraps.
class _StyleVisitor extends RecursiveAstVisitor<void> {
  _StyleVisitor(this.colorAdvice, this.wrapMap);

  final String colorAdvice;
  final Map<String, String> wrapMap;
  final found = <({int offset, StyleIssue issue, String message})>[];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _constructed(
      node,
      node.constructorName.type.name.lexeme,
      node.argumentList,
      methodName: node.constructorName.name?.name,
    );
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final (type, method) = switch (node.target) {
      null => (node.methodName.name, null),
      SimpleIdentifier(:final name) => (name, node.methodName.name),
      _ => (null, null),
    };
    if (type != null && type.startsWith(RegExp('[A-Z]'))) {
      _constructed(node, type, node.argumentList, methodName: method);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (node.prefix.name == 'Colors' &&
        !_allowedColorConstants.contains(node.identifier.name)) {
      _add(node, StyleIssue.literalColor, '${node.toSource()}: $colorAdvice');
    }
    super.visitPrefixedIdentifier(node);
  }

  void _constructed(
    AstNode node,
    String type,
    ArgumentList arguments, {
    String? methodName,
  }) {
    if (type == 'Color' &&
        (methodName == null ||
            _literalColorConstructors.contains(methodName))) {
      _add(node, StyleIssue.literalColor, 'literal Color: $colorAdvice');
    } else if (type == 'TextStyle' && _literalFontSize(arguments)) {
      _add(
        node,
        StyleIssue.literalFontSize,
        'literal fontSize: use Theme.of(context).textTheme',
      );
    } else if (methodName == null) {
      if (wrapMap[type] case final component?) {
        _add(node, StyleIssue.rawWidget, 'use $component instead of $type');
      }
    }
  }

  bool _literalFontSize(ArgumentList arguments) => arguments.arguments.any(
    (argument) =>
        argument is NamedArgument &&
        argument.name.lexeme == 'fontSize' &&
        (argument.argumentExpression is IntegerLiteral ||
            argument.argumentExpression is DoubleLiteral),
  );

  void _add(AstNode node, StyleIssue issue, String message) =>
      found.add((offset: node.offset, issue: issue, message: message));
}
