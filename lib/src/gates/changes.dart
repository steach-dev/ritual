import 'dart:io';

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

  /// Reads the changes of [root] against [baseRef] with git.
  static Future<ChangeSet> fromGit(Directory root, String baseRef) async {
    final status = await _git(root, [
      'diff',
      '--name-status',
      '--no-renames',
      baseRef,
    ]);
    final untracked = await _git(root, [
      'ls-files',
      '--others',
      '--exclude-standard',
    ]);
    final added = _addedLines(
      await _git(root, ['diff', '-U0', '--no-renames', baseRef]),
    );
    final files =
        <FileChange>[
            for (final line in _lines(status))
              if (line.split('\t') case [final code, final path])
                FileChange(path, switch (code) {
                  'A' => ChangeKind.added,
                  'D' => ChangeKind.deleted,
                  _ => ChangeKind.modified,
                }, addedLines: added[path] ?? const {}),
            for (final path in _lines(untracked))
              FileChange(
                path,
                ChangeKind.added,
                addedLines: _allLines(File('${root.path}/$path')),
              ),
          ]
          // Ritual's own folder (index, contracts, runs) is never part of the change under review.
          ..removeWhere((file) => file.path.startsWith('.ritual/'))
          ..sort((left, right) => left.path.compareTo(right.path));
    return ChangeSet(baseRef, files);
  }
}

/// Reads a file as it is at [ref], or null when it doesn't exist there.
Future<String?> readAtRef(Directory root, String ref, String path) async {
  final result = await Process.run('git', [
    'show',
    '$ref:$path',
  ], workingDirectory: root.path);
  return result.exitCode == 0 ? result.stdout as String : null;
}

final _hunk = RegExp(r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@');

/// New-side line numbers per file from a `git diff -U0`.
Map<String, Set<int>> _addedLines(String diff) {
  final added = <String, Set<int>>{};
  Set<int>? current;
  for (final line in diff.split('\n')) {
    if (line.startsWith('+++ ')) {
      current = line == '+++ /dev/null'
          ? null
          : (added[line.substring('+++ b/'.length)] = {});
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

Set<int> _allLines(File file) => file.existsSync()
    ? {for (var line = 1; line <= file.readAsLinesSync().length; line++) line}
    : const {};

Iterable<String> _lines(String output) =>
    output.split('\n').where((line) => line.isNotEmpty);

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
