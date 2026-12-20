/// What a public declaration is; [id] is its JSON and CLI name.
enum SymbolKind {
  classType('class'),
  widget('widget'),
  mixin('mixin'),
  extension('extension'),
  extensionType('extension_type'),
  enumType('enum'),
  function('function'),
  typedef('typedef'),
  variable('variable'),
  provider('provider'),

  /// A top-level design token such as Mix's `const primary = ColorToken('brand.primary')`.
  token('token');

  const SymbolKind(this.id);
  final String id;

  static SymbolKind? byId(String id) =>
      values.where((kind) => kind.id == id).firstOrNull;
}

/// A public top-level declaration, reduced to what an agent needs to reuse it.
class IndexedSymbol {
  const IndexedSymbol({
    required this.name,
    required this.kind,
    required this.signature,
    required this.file,
    this.line,
    this.doc,
    this.superclass,
    this.builds,
  });

  final String name;
  final SymbolKind kind;

  /// The declaration header (no body), whitespace-collapsed.
  final String signature;

  /// Project-relative path of the owning file; for generated code, the library that owns the part.
  final String file;

  /// 1-based line in [file]; null for symbols that live in generated parts.
  final int? line;

  /// First line of the doc comment.
  final String? doc;

  /// Superclass name of a class, used to recognise widgets built on project base classes.
  final String? superclass;

  /// For a class with a `build` method: the widget its returned expression constructs
  /// (`AppButton` → `FilledButton`), read syntactically. Feeds the design-system wrap map.
  final String? builds;

  String get location => line == null ? '$file (generated)' : '$file:$line';

  /// One-line listing used by `ritual find` and the MCP tools.
  String get summary => '${kind.id.padRight(14)} $location  $signature';

  IndexedSymbol withKind(SymbolKind newKind) => IndexedSymbol(
    name: name,
    kind: newKind,
    signature: signature,
    file: file,
    line: line,
    doc: doc,
    superclass: superclass,
    builds: builds,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'kind': kind.id,
    'signature': signature,
    'file': file,
    'line': line,
    'doc': doc,
    'superclass': superclass,
    'builds': builds,
  };

  /// Null when [json] doesn't have the shape [toJson] writes (e.g. a hand-edited cache).
  static IndexedSymbol? fromJson(Object? json) => switch (json) {
    {
      'name': final String name,
      'kind': final String kindId,
      'signature': final String signature,
      'file': final String file,
      'line': final int? line,
      'doc': final String? doc,
      'superclass': final String? superclass,
      'builds': final String? builds,
    }
        when SymbolKind.byId(kindId) != null =>
      IndexedSymbol(
        name: name,
        kind: SymbolKind.byId(kindId)!,
        signature: signature,
        file: file,
        line: line,
        doc: doc,
        superclass: superclass,
        builds: builds,
      ),
    _ => null,
  };
}

/// One parsed Dart file: its content hash, the project files it depends on, and its symbols.
class IndexedFile {
  const IndexedFile({
    required this.path,
    required this.hash,
    required this.dependencies,
    required this.symbols,
    this.partOf,
    this.mtimeMs,
    this.length,
  });

  /// Project-relative path.
  final String path;
  final String hash;

  /// Project files this file imports, exports or includes as parts (project-relative paths).
  final List<String> dependencies;
  final List<IndexedSymbol> symbols;

  /// The owning library when this file is a `part of` another.
  final String? partOf;

  /// Last-modified timestamp (ms since epoch) when indexed, for fast stat checks.
  final int? mtimeMs;

  /// File byte length when indexed, paired with [mtimeMs] for fast stat checks.
  final int? length;

  IndexedFile withStat({required int mtimeMs, required int length}) =>
      IndexedFile(
        path: path,
        hash: hash,
        dependencies: dependencies,
        symbols: symbols,
        partOf: partOf,
        mtimeMs: mtimeMs,
        length: length,
      );

  Map<String, Object?> toJson() => {
    'path': path,
    'hash': hash,
    'dependencies': dependencies,
    'part_of': partOf,
    'mtime_ms': ?mtimeMs,
    'length': ?length,
    'symbols': [for (final symbol in symbols) symbol.toJson()],
  };

  static IndexedFile? fromJson(Object? json) {
    if (json case {
      'path': final String path,
      'hash': final String hash,
      'dependencies': final List<Object?> dependencies,
      'part_of': final String? partOf,
      'symbols': final List<Object?> symbols,
    }) {
      final mtimeMs = json['mtime_ms'];
      final length = json['length'];
      final parsed = [
        for (final symbol in symbols) IndexedSymbol.fromJson(symbol),
      ];
      if (parsed.contains(null) ||
          dependencies.any((dep) => dep is! String) ||
          (mtimeMs != null && mtimeMs is! int) ||
          (length != null && length is! int)) {
        return null;
      }
      return IndexedFile(
        path: path,
        hash: hash,
        dependencies: dependencies.cast<String>(),
        symbols: parsed.nonNulls.toList(),
        partOf: partOf,
        mtimeMs: mtimeMs as int?,
        length: length as int?,
      );
    }
    return null;
  }
}
