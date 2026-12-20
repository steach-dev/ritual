import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;

import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/index/file_parser.dart';
import 'package:ritual_cli/src/index/index_model.dart';

/// Flutter and hooks/riverpod widget bases; project classes extending these (transitively)
/// are widgets.
const _widgetBases = {
  'StatelessWidget',
  'StatefulWidget',
  'InheritedWidget',
  'ConsumerWidget',
  'ConsumerStatefulWidget',
  'HookWidget',
  'StatefulHookWidget',
  'HookConsumerWidget',
  'StatefulHookConsumerWidget',
};

/// Name words that say nothing about what a symbol is (`AppButton` ~ `Button`).
const _noiseWords = {'app', 'my', 'custom', 'base'};
const _similarityThreshold = 0.6;
final _wordBoundary = RegExp(r'(?<=[a-z0-9])(?=[A-Z])|_');

/// The symbol index and import graph of one project, persisted at [cachePath].
///
/// shortcut: JSON file loaded in memory, fine to ~10k files; move to sqlite if eval repos
/// show load > 1 s.
class ProjectIndex {
  ProjectIndex(Iterable<IndexedFile> files, {this.reparsed = 0})
    : files = {for (final file in files) file.path: file};

  /// Bump whenever [FileParser] output changes: cached entries are reused by stat/hash.
  static const formatVersion = 3;
  static const cachePath = '.ritual/index.json';

  /// Project-relative path → parsed file.
  final Map<String, IndexedFile> files;

  /// Number of files parsed (not reused from a previous index) when this index was built.
  final int reparsed;

  /// Indexes every project `.dart` file under [root], reusing entries of [previous] whose
  /// stat (mtime + size) or content hash is unchanged.
  static ProjectIndex build(
    Directory root,
    FileParser parser, {
    ProjectIndex? previous,
  }) {
    var reparsed = 0;
    final indexed = <IndexedFile>[];
    for (final path in [
      ..._dartFiles(root, '', parser.localPackages.values.toSet()),
      ..._siblingFiles(root),
    ]) {
      final file = File(pathlib.join(root.path, path));
      final stat = file.statSync();
      final mtimeMs = stat.modified.millisecondsSinceEpoch;
      final length = stat.size;
      final known = previous?.files[path];
      if (known != null && known.mtimeMs == mtimeMs && known.length == length) {
        indexed.add(known);
        continue;
      }
      final content = file.readAsStringSync();
      if (known != null && known.hash == contentHash(content)) {
        indexed.add(known.withStat(mtimeMs: mtimeMs, length: length));
      } else {
        reparsed++;
        indexed.add(
          parser
              .parse(path, content)
              .withStat(mtimeMs: mtimeMs, length: length),
        );
      }
    }
    return ProjectIndex(indexed, reparsed: reparsed);
  }

  /// Every public symbol, with classes that are widgets reported as [SymbolKind.widget].
  late final List<IndexedSymbol> symbols = _classifyWidgets([
    for (final file in files.values) ...file.symbols,
  ]);

  /// Symbols whose name contains [query] (case-insensitive): exact matches first, then prefixes.
  List<IndexedSymbol> find(String query, {SymbolKind? kind}) {
    final needle = query.toLowerCase();
    int rank(IndexedSymbol symbol) {
      final name = symbol.name.toLowerCase();
      if (name == needle) return 0;
      return name.startsWith(needle) ? 1 : 2;
    }

    return _ofKind(
        kind,
      ).where((symbol) => symbol.name.toLowerCase().contains(needle)).toList()
      ..sort(
        (left, right) => switch (rank(left).compareTo(rank(right))) {
          0 => left.name.compareTo(right.name),
          final order => order,
        },
      );
  }

  /// Symbols whose name means the same as [name] once split into words and stripped of noise
  /// words (`PrimaryButton` ~ `AppPrimaryButton` ~ `ButtonPrimary`), most similar first.
  List<IndexedSymbol> similar(String name, {SymbolKind? kind}) {
    final words = nameWords(name);
    final scored =
        [
            for (final symbol in _ofKind(kind))
              (symbol: symbol, score: _jaccard(words, nameWords(symbol.name))),
          ].where((match) => match.score >= _similarityThreshold).toList()
          ..sort((left, right) => right.score.compareTo(left.score));
    return [for (final match in scored) match.symbol];
  }

  /// Files that import, export or include [path] directly (a part counts as its owner).
  Set<String> importers(String path) {
    final target = files[path]?.partOf ?? path;
    return {
      for (final file in files.values)
        if (file.dependencies.contains(target) && file.path != target)
          file.path,
    };
  }

  /// Test files under `test/` that depend on [path], directly or through other files.
  Set<String> testsFor(String path) {
    final seen = <String>{};
    final pending = [files[path]?.partOf ?? path];
    while (pending.isNotEmpty) {
      for (final importer in importers(pending.removeLast())) {
        if (seen.add(importer)) pending.add(importer);
      }
    }
    return {
      for (final file in seen)
        if (file.startsWith('test/') && file.endsWith('_test.dart')) file,
    };
  }

  Map<String, Object?> toJson() => {
    'version': formatVersion,
    'files': [for (final file in files.values) file.toJson()],
  };

  /// The index saved under [root], or null when absent, from another format version, or corrupt.
  static ProjectIndex? load(Directory root) {
    final cache = File(pathlib.join(root.path, cachePath));
    if (!cache.existsSync()) return null;
    try {
      if (jsonDecode(cache.readAsStringSync()) case {
        'version': formatVersion,
        'files': final List<Object?> raw,
      }) {
        final parsed = [for (final file in raw) IndexedFile.fromJson(file)];
        return parsed.contains(null) ? null : ProjectIndex(parsed.nonNulls);
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  void save(Directory root) {
    File(pathlib.join(root.path, cachePath))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(toJson()));
  }

  Iterable<IndexedSymbol> _ofKind(SymbolKind? kind) =>
      kind == null ? symbols : symbols.where((symbol) => symbol.kind == kind);
}

/// The `lib/` files of the task's other packages, as `../name/lib/…`.
Iterable<String> _siblingFiles(Directory root) sync* {
  for (final package in taskPackages(root).where((name) => name != '.')) {
    final lib = Directory(pathlib.join(root.path, package, 'lib'));
    if (lib.existsSync()) yield* _dartFiles(lib, '$package/lib', const {});
  }
}

/// Project-relative `.dart` paths under [dir], skipping hidden dirs, `build/` and nested packages.
/// Project `.dart` files; folders with their own pubspec are skipped unless listed in [local].
Iterable<String> _dartFiles(
  Directory dir,
  String relative,
  Set<String> local,
) sync* {
  final entries = dir.listSync(followLinks: false)
    ..sort((left, right) => left.path.compareTo(right.path));
  for (final entry in entries) {
    final name = pathlib.basename(entry.path);
    final path = relative.isEmpty ? name : '$relative/$name';
    if (entry is File && name.endsWith('.dart')) {
      yield path;
    } else if (entry is Directory &&
        _isProjectDir(entry, name, local.contains(path))) {
      yield* _dartFiles(entry, path, local);
    }
  }
}

bool _isProjectDir(Directory dir, String name, bool localPackage) =>
    !name.startsWith('.') &&
    name != 'build' &&
    (localPackage ||
        !File(pathlib.join(dir.path, 'pubspec.yaml')).existsSync());

List<IndexedSymbol> _classifyWidgets(List<IndexedSymbol> symbols) {
  final widgets = {..._widgetBases};
  var grew = true;
  while (grew) {
    final before = widgets.length;
    widgets.addAll([
      for (final symbol in symbols)
        if (symbol.kind == SymbolKind.classType &&
            widgets.contains(symbol.superclass))
          symbol.name,
    ]);
    grew = widgets.length > before;
  }
  return [
    for (final symbol in symbols)
      symbol.kind == SymbolKind.classType && widgets.contains(symbol.name)
          ? symbol.withKind(SymbolKind.widget)
          : symbol,
  ];
}

/// Lowercased camelCase/snake_case words of [name], without noise words like `app` or `my`.
Set<String> nameWords(String name) => {
  for (final word in name.split(_wordBoundary))
    if (word.isNotEmpty && !_noiseWords.contains(word.toLowerCase()))
      word.toLowerCase(),
};

double _jaccard(Set<String> left, Set<String> right) {
  final union = left.union(right).length;
  return union == 0 ? 0 : left.intersection(right).length / union;
}
