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

/// The project inside Ritual's persistent worktree (`.ritual/wt`, spike S2), on branch
/// `ritual/<task>`. A fresh run resets it to the base commit and drops untracked files except
/// `.dart_tool` (keeping build caches warm); a resumed run keeps its edits. Packages are resolved
/// offline either way.
Future<Directory> prepareWorktree(
  Directory root,
  RunState state, {
  required bool fresh,
}) async {
  final prefix = (await git(root, ['rev-parse', '--show-prefix'])).trim();
  final worktree = Directory(pathlib.join(root.path, '.ritual', 'wt'));
  if (!worktree.existsSync()) {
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
    await Process.run(
      pubGet.first,
      pubGet.skip(1).toList(),
      workingDirectory: pathlib.join(project.path, package),
    );
  }
  return project;
}

/// The change so far against [base], new files included, at most [limit] characters.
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
