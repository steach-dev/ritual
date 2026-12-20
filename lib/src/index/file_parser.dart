import 'dart:convert';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;

import 'package:ritual_cli/src/index/index_model.dart';

/// Turns one Dart file into an [IndexedFile] from syntax alone (no resolution), so each file
/// can be re-parsed on its own when its content changes.
class FileParser {
  FileParser({
    required this.packageName,
    required List<String> generatedGlobs,
    this.localPackages = const {},
  }) : _generated = [for (final glob in generatedGlobs) Glob(glob)];

  /// The project's pubspec name, used to map `package:<name>/…` imports to `lib/…`.
  final String packageName;

  /// Packages inside the project (name → folder), whose `package:` imports are project files.
  final Map<String, String> localPackages;
  final List<Glob> _generated;

  bool isGenerated(String path) => _generated.any((glob) => glob.matches(path));

  /// [path] is project-relative with `/` separators.
  IndexedFile parse(String path, String content) {
    final unit = parseString(content: content, throwIfDiagnostics: false).unit;
    final partOf = unit.directives
        .whereType<PartOfDirective>()
        .map((directive) => _resolve(path, directive.uri?.stringValue))
        .nonNulls
        .firstOrNull;
    // Generated parts are attributed to the library that owns them: agents edit the owner.
    final owner = partOf != null && isGenerated(path) ? partOf : null;
    final source = _Source(
      unit.lineInfo,
      content,
      owner ?? path,
      owner != null,
    );
    return IndexedFile(
      path: path,
      hash: contentHash(content),
      dependencies: _dependencies(path, unit.directives),
      partOf: partOf,
      symbols: [
        for (final declaration in unit.declarations)
          ...source.symbolsOf(declaration),
      ],
    );
  }

  List<String> _dependencies(String path, List<Directive> directives) => {
    for (final directive in directives)
      if (directive is UriBasedDirective && directive is! PartOfDirective)
        ?_resolve(path, directive.uri.stringValue),
  }.toList();

  /// Project-relative path for a project URI; null for SDK, other packages and outside files.
  String? _resolve(String from, String? uri) {
    if (uri == null) return null;
    if (_packageUri.firstMatch(uri) case final match?) {
      final name = match.group(1)!;
      final folder = name == packageName ? '' : localPackages[name];
      if (folder == null) return null;
      return pathlib.posix.join(folder, 'lib', match.group(2));
    }
    if (uri.contains(':')) return null;
    final resolved = pathlib.posix.normalize(
      pathlib.posix.join(pathlib.posix.dirname(from), uri),
    );
    return resolved.startsWith('..') ? null : resolved;
  }
}

/// FNV-1a (64-bit) of the UTF-8 bytes: cheap change detection, not security.
String contentHash(String content) {
  var hash = 0xcbf29ce484222325;
  for (final byte in utf8.encode(content)) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  final high = (hash >>> 32).toRadixString(16).padLeft(8, '0');
  final low = (hash & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return '$high$low';
}

final _providerHead = RegExp(r'^(?=[A-Z])\w*Provider\b');
final _tokenHead = RegExp(r'^(?=[A-Z])\w*Token\(');
final _packageUri = RegExp(r'^package:(\w+)/(.+)$');
final _whitespace = RegExp(r'\s+');

class _Source {
  _Source(this.lines, this.content, this.file, this.generated);

  final LineInfo lines;
  final String content;
  final String file;
  final bool generated;

  Iterable<IndexedSymbol> symbolsOf(CompilationUnitMember declaration) {
    final symbols = declaration is TopLevelVariableDeclaration
        ? _variables(declaration)
        : [?_declared(declaration)];
    return symbols.where((symbol) => !symbol.name.startsWith('_'));
  }

  IndexedSymbol? _declared(CompilationUnitMember declaration) {
    final ({Token name, SymbolKind kind, int? headerEnd})? shape =
        switch (declaration) {
          ClassDeclaration(:final namePart, :final body) => (
            name: namePart.typeName,
            kind: SymbolKind.classType,
            headerEnd: body.offset,
          ),
          MixinDeclaration(:final name, :final body) => (
            name: name,
            kind: SymbolKind.mixin,
            headerEnd: body.offset,
          ),
          ExtensionDeclaration(:final name?, :final body) => (
            name: name,
            kind: SymbolKind.extension,
            headerEnd: body.offset,
          ),
          EnumDeclaration(:final namePart, :final body) => (
            name: namePart.typeName,
            kind: SymbolKind.enumType,
            headerEnd: body.offset,
          ),
          ExtensionTypeDeclaration(:final namePart, :final body) => (
            name: namePart.typeName,
            kind: SymbolKind.extensionType,
            headerEnd: body.offset,
          ),
          TypeAlias(:final name) => (
            name: name,
            kind: SymbolKind.typedef,
            headerEnd: null,
          ),
          FunctionDeclaration(:final name, :final functionExpression) => (
            name: name,
            kind: SymbolKind.function,
            headerEnd: functionExpression.body.offset,
          ),
          _ => null,
        };
    if (shape == null) return null;
    return _symbol(
      declaration,
      shape.name,
      shape.kind,
      headerEnd: shape.headerEnd,
    );
  }

  Iterable<IndexedSymbol> _variables(TopLevelVariableDeclaration declaration) {
    final list = declaration.variables;
    final prefix = [
      list.keyword?.lexeme,
      list.type?.toSource(),
    ].nonNulls.join(' ');
    return [
      for (final variable in list.variables)
        _variable(declaration, variable, prefix),
    ];
  }

  IndexedSymbol _variable(
    TopLevelVariableDeclaration declaration,
    VariableDeclaration variable,
    String prefix,
  ) {
    final initializer = variable.initializer?.toSource() ?? '';
    final provider = _providerHead.firstMatch(initializer)?.group(0);
    final name = variable.name.lexeme;
    return IndexedSymbol(
      name: name,
      kind: provider != null
          ? SymbolKind.provider
          : _tokenHead.hasMatch(initializer)
          ? SymbolKind.token
          : SymbolKind.variable,
      signature: provider == null
          ? '$prefix $name'.trim()
          : '$name = $provider',
      file: file,
      line: _line(variable.name),
      doc: _doc(declaration.documentationComment),
    );
  }

  IndexedSymbol _symbol(
    AnnotatedNode declaration,
    Token name,
    SymbolKind kind, {
    int? headerEnd,
  }) {
    final type = declaration is ClassDeclaration ? declaration : null;
    final start = declaration.firstTokenAfterCommentAndMetadata.offset;
    final header = content.substring(start, headerEnd ?? declaration.end);
    return IndexedSymbol(
      name: name.lexeme,
      kind: kind,
      signature: header.replaceAll(_whitespace, ' ').trim(),
      file: file,
      line: _line(name),
      doc: _doc(declaration.documentationComment),
      superclass: type?.extendsClause?.superclass.name.lexeme,
      builds: type == null ? null : _builds(type),
    );
  }

  int? _line(Token name) =>
      generated ? null : lines.getLocation(name.offset).lineNumber;

  String? _doc(Comment? comment) {
    final text = comment?.tokens.firstOrNull?.lexeme
        .replaceFirst(RegExp(r'^(///|/\*\*)'), '')
        .replaceFirst(RegExp(r'\*/$'), '')
        .trim();
    return text == null || text.isEmpty ? null : text;
  }
}

/// The widget a class's `build` method returns, when it is a direct constructor call.
String? _builds(ClassDeclaration declaration) {
  final build = declaration.body.members
      .whereType<MethodDeclaration>()
      .where((method) => method.name.lexeme == 'build')
      .firstOrNull;
  final returned = switch (build?.body) {
    ExpressionFunctionBody(:final expression) => expression,
    BlockFunctionBody(:final block) =>
      block.statements.whereType<ReturnStatement>().lastOrNull?.expression,
    _ => null,
  };
  final name = switch (returned) {
    InstanceCreationExpression(:final constructorName) =>
      constructorName.type.name.lexeme,
    MethodInvocation(target: null, :final methodName) => methodName.name,
    _ => null,
  };
  return name != null && name.startsWith(RegExp('[A-Z]')) ? name : null;
}
