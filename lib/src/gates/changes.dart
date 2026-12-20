import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;

/// How a file differs from the base ref.
enum ChangeKind { added, modified, deleted }

/// One changed file; [addedLines] are the 1-based lines that are new in the working tree
/// (every line for an added file).
class FileChange {
  const FileChange(this.path, this.kind, {this.addedLines = const {}});

  final String path;
  final ChangeKind kind;
  final Set<int> addedLines;
}

bool _isIgnoredToolPath(String path) =>
    path.startsWith('.ritual/') ||
    path.startsWith('.dart_tool/') ||
    path.startsWith('build/test_cache/') ||
    path.startsWith('build/ritual/');

/// The working tree of a git repository compared with [baseRef], untracked files included.
class ChangeSet {
  const ChangeSet(this.baseRef, this.files);

  final String baseRef;
  final List<FileChange> files;

  Set<String> get paths => {for (final file in files) file.path};

  /// Changed Dart files that still exist.
  List<String> get dartFiles => [
    for (final file in files)
      if (file.kind != ChangeKind.deleted && file.path.endsWith('.dart'))
        file.path,
  ];

  Set<int> addedLines(String path) =>
      files.where((file) => file.path == path).firstOrNull?.addedLines ??
      const {};

  /// Reads the changes of [root] against [baseRef] with git, in each of [packages] (paths
  /// relative to [root]); files of another package are listed as `../name/…`.
  static Future<ChangeSet> fromGit(
    Directory root,
    String baseRef, {
    List<String> packages = const ['.'],
  }) async {
    final files =
        <FileChange>[
            for (final package in packages)
              ...await _changesIn(root, baseRef, package),
          ]
          // Ritual's own folder and Dart/Flutter tool caches are never part of the change under review.
          ..removeWhere((file) => _isIgnoredToolPath(file.path))
          ..sort((left, right) => left.path.compareTo(right.path));
    return ChangeSet(baseRef, files);
  }
}

/// The changes under [package], with paths as seen from [root]. `--relative` matters when the
/// project is a subfolder of its repository: git otherwise reports repository paths.
Future<List<FileChange>> _changesIn(
  Directory root,
  String baseRef,
  String package,
) async {
  final directory = package == '.'
      ? root
      : Directory(pathlib.join(root.path, package));
  String fromRoot(String path) => package == '.' ? path : '$package/$path';
  final status = await _git(directory, [
    '-c', 'core.quotePath=false', //
    'diff', '--no-ext-diff', '--name-status', '--no-renames', '--relative',
    baseRef,
  ]);
  final untracked = await _git(directory, [
    '-c', 'core.quotePath=false', //
    'ls-files', '--others', '--exclude-standard',
  ]);
  final added = _addedLines(
    await _git(directory, [
      '-c', 'diff.noprefix=false', '-c', 'core.quotePath=false', //
      'diff', '--no-ext-diff', '-U0', '--no-renames', '--relative', baseRef,
    ]),
  );
  return [
    for (final line in _lines(status))
      if (line.split('\t') case [final code, final path])
        FileChange(fromRoot(path), switch (code) {
          'A' => ChangeKind.added,
          'D' => ChangeKind.deleted,
          _ => ChangeKind.modified,
        }, addedLines: added[path] ?? const {}),
    for (final path in _lines(untracked))
      if (!_isIgnoredToolPath(fromRoot(path)))
        FileChange(
          fromRoot(path),
          ChangeKind.added,
          addedLines: _allLines(File(pathlib.join(directory.path, path))),
        ),
  ];
}

/// Reads a file as it is at [ref], or null when it doesn't exist there.
Future<String?> readAtRef(Directory root, String ref, String path) async {
  final result = await Process.run('git', [
    'show',
    '$ref:./$path',
  ], workingDirectory: root.path);
  return result.exitCode == 0 ? result.stdout as String : null;
}

final _hunk = RegExp(r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@');

/// New-side line numbers per file from a `git diff -U0`.
Map<String, Set<int>> _addedLines(String diff) {
  final added = <String, Set<int>>{};
  Set<int>? current;
  for (final line in const LineSplitter().convert(diff)) {
    if (line.startsWith('+++ ')) {
      current = line == '+++ /dev/null'
          ? null
          : (added[line.startsWith('+++ b/')
                    ? line.substring('+++ b/'.length)
                    : line.substring('+++ '.length)] =
                {});
    } else if (_hunk.firstMatch(line) case final match? when current != null) {
      final start = int.parse(match.group(1)!);
      final count = int.parse(match.group(2) ?? '1');
      current.addAll([
        for (var offset = 0; offset < count; offset++) start + offset,
      ]);
    }
  }
  return added;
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

Iterable<String> _lines(String output) =>
    const LineSplitter().convert(output).where((line) => line.isNotEmpty);

Future<String> _git(Directory root, List<String> arguments) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: root.path,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      'git',
      arguments,
      '${result.stderr}',
      result.exitCode,
    );
  }
  return result.stdout as String;
}
