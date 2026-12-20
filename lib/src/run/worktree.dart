import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/run/run_state.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

const _noInputExitCode = 66; // EX_NOINPUT

/// The commit [ref] names in [root]'s repository.
Future<String> resolveCommit(Directory root, String ref) async =>
    (await git(root, ['rev-parse', '--verify', '$ref^{commit}'])).trim();

/// The project inside Ritual's per-task worktree (`.ritual/wt/<task>`), on branch
/// `ritual/<task>`. A fresh run resets it to the base commit and drops untracked files except
/// `.dart_tool` (keeping build caches warm); a resumed run keeps its edits.
Future<Directory> prepareWorktree(
  Directory root,
  RunState state, {
  required bool fresh,
}) async {
  final prefix = (await git(root, ['rev-parse', '--show-prefix'])).trim();
  final safeTask = state.task.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_');
  final worktree = Directory(
    pathlib.join(root.path, '.ritual', 'wt', safeTask),
  );
  if (!worktree.existsSync()) {
    worktree.parent.createSync(recursive: true);
    await git(root, ['worktree', 'prune']);
    await git(root, [
      'worktree', 'add', '--detach', worktree.absolute.path, state.base, //
    ]);
  }
  if (fresh) {
    await git(worktree, [
      'checkout',
      '-q',
      '-f',
      '-B',
      state.branch,
      state.base,
    ]);
    await git(worktree, ['clean', '-q', '-fdx', '-e', '.dart_tool']);
  }
  final project = Directory(pathlib.join(worktree.path, prefix));
  final profile = detect(project);
  final toolchain = Toolchain.resolve(project);
  final pubGet = [
    ...(profile.usesFlutter ? toolchain.flutter : toolchain.dart),
    'pub', 'get', '--offline', //
  ];
  for (final package in taskPackages(project)) {
    final resolved = await Process.run(
      pubGet.first,
      pubGet.skip(1).toList(),
      workingDirectory: pathlib.join(project.path, package),
      runInShell: needsShell(pubGet.first),
    );
    if (resolved.exitCode != 0) {
      throw ProjectUnavailable(
        '${pubGet.join(' ')} failed in worktree ($package): '
        '${'${resolved.stderr}'.trim()}',
        _noInputExitCode,
      );
    }
  }
  return project;
}

const _excludedGeneratedDiff = [
  ':!*.g.dart',
  ':!*.freezed.dart',
  ':!*.gr.dart',
  ':!*.mocks.dart',
];

/// The change so far against [base], new files included, excluding generated files when
/// truncated so hand-written code stays visible within [limit] characters.
Future<String> diffAgainst(
  Directory project,
  String base, {
  int limit = 20000,
}) async {
  await git(project, [
    'add',
    '-A',
    '--intent-to-add',
    ...taskPackages(project),
  ]);
  final diff = await git(project, [
    'diff',
    base,
    '--',
    ...taskPackages(project),
    if (limit < (1 << 29)) ..._excludedGeneratedDiff,
  ]);
  return diff.length <= limit
      ? diff
      : '${diff.substring(0, limit)}\n… diff cut at $limit characters';
}

/// `git diff --stat` of [project] against [base], untracked files included.
Future<String> diffStat(Directory project, String base) async {
  await git(project, [
    'add',
    '-A',
    '--intent-to-add',
    ...taskPackages(project),
  ]);
  return git(project, ['diff', '--stat', base, '--', ...taskPackages(project)]);
}

/// Commits everything in [project] with [message], under the user's git identity, or Ritual's
/// when the repository has none.
Future<void> commitAll(Directory project, String message) async {
  await git(project, ['add', '-A', ...taskPackages(project)]);
  final identity = await Process.run('git', [
    'config',
    'user.email',
  ], workingDirectory: project.path);
  await git(project, [
    if (identity.exitCode != 0) ...[
      '-c', 'user.name=Ritual', '-c', 'user.email=ritual@localhost', //
    ],
    'commit', '-q', '--no-verify', '-m', message, //
  ]);
}

/// Runs git in [dir]; a failure is a [ProjectUnavailable] with git's message.
Future<String> git(Directory dir, List<String> arguments) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: dir.path,
  );
  if (result.exitCode != 0) {
    throw ProjectUnavailable(
      'git ${arguments.join(' ')} failed: ${'${result.stderr}'.trim()}',
      _noInputExitCode,
    );
  }
  return result.stdout as String;
}
