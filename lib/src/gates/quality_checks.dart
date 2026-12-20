import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/enforcement.dart';
import 'package:ritual_cli/src/detect/detect.dart';

/// Deterministic AST quality checks that catch common AI Flutter/Dart anti-patterns not
/// covered by `flutter_lints`.
enum QualityIssue {
  undisposedController('undisposed_controller', highConfidence: true),
  controllerInBuild('controller_in_build', highConfidence: true),
  riverpodWatchInCallback('riverpod_watch_in_callback', highConfidence: true),
  emptyCatch('empty_catch', highConfidence: false),
  hardcodedStringL10n('hardcoded_string_l10n', highConfidence: false),
  oversizedBuild('oversized_build', highConfidence: false);

  const QualityIssue(this.code, {required this.highConfidence});

  final String code;
  final bool highConfidence;

  EnforcedCheck get check =>
      highConfidence ? EnforcedCheck.quality : EnforcedCheck.qualitySoft;
}

typedef QualityFinding = ({
  String file,
  int line,
  QualityIssue issue,
  String message,
});

/// Disposable controller / subscription types that must be disposed in `State.dispose()`.
const _disposableTypes = {
  'TextEditingController',
  'FocusNode',
  'ScrollController',
  'PageController',
  'TabController',
  'AnimationController',
  'StreamSubscription',
};

/// Disposable controllers that must never be instantiated directly inside `build()`.
const _buildForbiddenControllers = {
  'TextEditingController',
  'FocusNode',
  'ScrollController',
  'PageController',
  'TabController',
  'AnimationController',
};

final _hasLetters = RegExp('[A-Za-z]');

/// Whether [root]/[profile] uses Flutter localization (`flutter_localizations`, `l10n.yaml`, or `.arb`).
bool usesLocalization(Directory root, ProjectProfile profile) {
  if (!profile.usesFlutter) return false;
  if (profile.packages.containsKey('flutter_localizations') ||
      File(pathlib.join(root.path, 'l10n.yaml')).existsSync()) {
    return true;
  }
  final lib = Directory(pathlib.join(root.path, 'lib'));
  return lib.existsSync() &&
      lib
          .listSync(recursive: true)
          .any((entry) => entry is File && entry.path.endsWith('.arb'));
}

/// Settings for [findQualityIssues].
typedef QualityOptions = ({
  ProjectProfile profile,
  bool checkL10n,
  int maxBuildLines,
});

/// Runs AST quality checks on [unit] for [path], scoped strictly to [addedLines].
List<QualityFinding> findQualityIssues(
  CompilationUnit unit,
  String path,
  Set<int> addedLines,
  QualityOptions options,
) {
  if (addedLines.isEmpty) return const [];
  final profile = options.profile;
  final usesRiverpod =
      profile.frameworks[FrameworkCategory.state] == Framework.riverpod ||
      profile.packages.keys.any((pkg) => pkg.contains('riverpod'));
  final visitor = _QualityVisitor(
    unit: unit,
    path: path,
    addedLines: addedLines,
    isFlutter: profile.usesFlutter,
    usesRiverpod: usesRiverpod,
    checkL10n: options.checkL10n,
    maxBuildLines: options.maxBuildLines,
  );
  unit.accept(visitor);
  return visitor.findings;
}

class _QualityVisitor extends RecursiveAstVisitor<void> {
  _QualityVisitor({
    required this.unit,
    required this.path,
    required this.addedLines,
    required this.isFlutter,
    required this.usesRiverpod,
    required this.checkL10n,
    required this.maxBuildLines,
  });

  final CompilationUnit unit;
  final String path;
  final Set<int> addedLines;
  final bool isFlutter;
  final bool usesRiverpod;
  final bool checkL10n;
  final int maxBuildLines;
  final findings = <QualityFinding>[];

  int _lineOf(int offset) => unit.lineInfo.getLocation(offset).lineNumber;

  void _report(int offset, QualityIssue issue, String message) {
    final line = _lineOf(offset);
    if (addedLines.contains(line)) {
      findings.add((file: path, line: line, issue: issue, message: message));
    }
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (isFlutter) _checkStateDisposal(node);
    if (usesRiverpod) _checkRiverpodCallbacks(node);
    super.visitClassDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (isFlutter && node.name.lexeme == 'build') {
      _checkOversizedBuild(node);
      _checkControllersInBuild(node);
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    if (node.body.statements.isEmpty) {
      _report(
        node.offset,
        QualityIssue.emptyCatch,
        'empty catch block silently swallows errors; handle, log, or rethrow',
      );
    }
    super.visitCatchClause(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (checkL10n) {
      _checkHardcodedText(
        node.constructorName.type.name.lexeme,
        node.constructorName.name?.name,
        node.argumentList,
      );
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (checkL10n && node.target == null) {
      _checkHardcodedText(node.methodName.name, null, node.argumentList);
    }
    super.visitMethodInvocation(node);
  }

  void _checkStateDisposal(ClassDeclaration node) {
    final superclass = node.extendsClause?.superclass.name.lexeme ?? '';
    if (superclass != 'State' && !superclass.endsWith('State')) return;
    final members = node.body.members;
    final disposed = _disposedNames(members);
    for (final field in members.whereType<FieldDeclaration>()) {
      if (field.isStatic) continue;
      final declaredType = _typeName(field.fields.type);
      for (final variable in field.fields.variables) {
        final initializer = variable.initializer;
        if (initializer != null &&
            initializer.toSource().startsWith('widget.')) {
          continue;
        }
        final type = _disposableTypeOf(declaredType, initializer);
        if (type == null) continue;
        final name = variable.name.lexeme;
        if (!disposed.contains(name)) {
          _report(
            variable.offset,
            QualityIssue.undisposedController,
            '$name ($type) is never disposed in dispose()',
          );
        }
      }
    }
  }

  void _checkOversizedBuild(MethodDeclaration node) {
    final start = _lineOf(node.offset);
    final end = _lineOf(node.end);
    final span = end - start + 1;
    if (span <= maxBuildLines) return;
    if (!addedLines.any((line) => line >= start && line <= end)) return;
    findings.add((
      file: path,
      line: start,
      issue: QualityIssue.oversizedBuild,
      message:
          'build() is $span lines (limit $maxBuildLines); extract smaller StatelessWidget classes',
    ));
  }

  void _checkControllersInBuild(MethodDeclaration node) {
    final collector = _BuildControllerVisitor();
    node.body.accept(collector);
    for (final (:offset, :type) in collector.found) {
      _report(
        offset,
        QualityIssue.controllerInBuild,
        '$type instantiated inside build(); move to State.initState() and dispose it',
      );
    }
  }

  void _checkRiverpodCallbacks(ClassDeclaration node) {
    for (final method in node.body.members.whereType<MethodDeclaration>()) {
      final collector = _RiverpodWatchVisitor(
        inBuild: method.name.lexeme == 'build',
      );
      method.body.accept(collector);
      for (final offset in collector.offsets) {
        _report(
          offset,
          QualityIssue.riverpodWatchInCallback,
          'use ref.read(...) instead of ref.watch(...) inside callbacks or non-build methods',
        );
      }
    }
  }

  void _checkHardcodedText(
    String widgetName,
    String? ctorName,
    ArgumentList arguments,
  ) {
    if ((widgetName != 'Text' && widgetName != 'SelectableText') ||
        ctorName != null) {
      return;
    }
    final first = arguments.arguments.firstOrNull;
    if (first is! SimpleStringLiteral) return;
    final value = first.value.trim();
    if (value.length < 3 ||
        !_hasLetters.hasMatch(value) ||
        value.startsWith('http://') ||
        value.startsWith('https://') ||
        value.startsWith('/')) {
      return;
    }
    _report(
      first.offset,
      QualityIssue.hardcodedStringL10n,
      'hardcoded UI string "$value": use AppLocalizations instead',
    );
  }
}

Set<String> _disposedNames(NodeList<ClassMember> members) {
  final dispose = members
      .whereType<MethodDeclaration>()
      .where((method) => method.name.lexeme == 'dispose')
      .firstOrNull;
  if (dispose == null) return const {};
  final collector = _DisposedNameVisitor();
  dispose.body.accept(collector);
  return collector.names;
}

String? _typeName(TypeAnnotation? type) => switch (type) {
  NamedType(:final name) => name.lexeme,
  _ => null,
};

String? _disposableTypeOf(String? declaredType, Expression? initializer) {
  if (declaredType != null && _disposableTypes.contains(declaredType)) {
    return declaredType;
  }
  final constructed = switch (initializer) {
    InstanceCreationExpression(:final constructorName) =>
      constructorName.type.name.lexeme,
    MethodInvocation(target: null, :final methodName) => methodName.name,
    _ => null,
  };
  return constructed != null && _disposableTypes.contains(constructed)
      ? constructed
      : null;
}

class _DisposedNameVisitor extends RecursiveAstVisitor<void> {
  final names = <String>{};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final method = node.methodName.name;
    if (method == 'dispose' || method == 'cancel') {
      final name = switch (node.target) {
        SimpleIdentifier(:final name) => name,
        PropertyAccess(:final propertyName) => propertyName.name,
        PrefixedIdentifier(:final identifier) => identifier.name,
        _ => null,
      };
      if (name != null) names.add(name);
    }
    super.visitMethodInvocation(node);
  }
}

class _BuildControllerVisitor extends RecursiveAstVisitor<void> {
  final found = <({int offset, String type})>[];

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Skip nested event callbacks inside build(); direct build-body creations always leak.
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type.name.lexeme;
    if (_buildForbiddenControllers.contains(type)) {
      found.add((offset: node.offset, type: type));
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null &&
        _buildForbiddenControllers.contains(node.methodName.name)) {
      found.add((offset: node.offset, type: node.methodName.name));
    }
    super.visitMethodInvocation(node);
  }
}

class _RiverpodWatchVisitor extends RecursiveAstVisitor<void> {
  _RiverpodWatchVisitor({required this.inBuild});

  final bool inBuild;
  final offsets = <int>[];
  var _callbackDepth = 0;

  @override
  void visitFunctionExpression(FunctionExpression node) {
    final params = node.parameters?.parameters ?? const <FormalParameter>[];
    final shadowsRef = params.any((param) => param.name?.lexeme == 'ref');
    if (shadowsRef) {
      // Builder lambda like Consumer(builder: (context, ref, child) => ref.watch(...)).
      return;
    }
    _callbackDepth++;
    super.visitFunctionExpression(node);
    _callbackDepth--;
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final isWatch =
        node.methodName.name == 'watch' &&
        switch (node.target) {
          SimpleIdentifier(name: 'ref') => true,
          PropertyAccess(propertyName: SimpleIdentifier(name: 'ref')) => true,
          _ => false,
        };
    if (isWatch && (!inBuild || _callbackDepth > 0)) {
      offsets.add(node.offset);
    }
    super.visitMethodInvocation(node);
  }
}
