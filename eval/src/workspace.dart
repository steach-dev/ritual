import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/config/config_file.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/init/proposal.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

import 'eval_task.dart';

/// Folders never copied into a workspace: build output and tool state.
const _skipped = {'.dart_tool', 'build', '.ritual', '.git'};

/// A fresh, resolved, committed copy of [task]'s repo under [scratch], with the contract in place
/// and a `ritual.yaml` from init's defaults capped at [budgetUsd] per run. Returns its folder.
Future<Directory> prepareWorkspace(
  EvalTask task, {
  required Directory repos,
  required Directory scratch,
  required double budgetUsd,
}) async {
  final workspace = await scratch.createTemp('${task.id}_');
  _copy(Directory(pathlib.join(repos.path, task.repo)), workspace);
  File(
    pathlib.join(workspace.path, '.gitignore'),
  ).writeAsStringSync('.dart_tool/\nbuild/\n.ritual/\n');
  final toolchain = Toolchain.resolve(workspace);
  final runner = TestRunner.of(detect(workspace));
  await run(workspace, [
    ...(runner == TestRunner.flutter ? toolchain.flutter : toolchain.dart),
    'pub', 'get', '--offline', //
  ]);
  _writeConfig(workspace, budgetUsd);
  task.contractFile.copySync(
    (File(
      pathlib.join(
        workspace.path,
        '.ritual',
        'tasks',
        task.id,
        'contract.yaml',
      ),
    )..parent.createSync(recursive: true)).path,
  );
  await run(workspace, ['git', 'init', '--quiet']);
  await run(workspace, ['git', 'add', '-A']);
  await run(workspace, [
    'git', '-c', 'user.name=eval', '-c', 'user.email=eval@localhost', //
    '-c', 'commit.gpgsign=false', 'commit', '--quiet', '-m', 'base',
  ]);
  return workspace;
}

/// What `ritual init` would write with every default, plus the eval's per-run budget.
void _writeConfig(Directory workspace, double budgetUsd) {
  final project = openProject(workspace);
  final proposed = propose(project.profile, project.index).toConfig((
    enforceLayers: true,
    requireTests: true,
    stateFramework: null,
    useDesignSystem: true,
  ));
  writeConfig(
    workspace,
    RitualConfig(
      generatedGlobs: proposed.generatedGlobs,
      frameworkOverrides: proposed.frameworkOverrides,
      layers: proposed.layers,
      ui: proposed.ui,
      requireTestsForNewPublicApi: proposed.requireTestsForNewPublicApi,
      budgets: Budgets(runUsd: budgetUsd, runMinutes: 30),
    ),
    overwrite: true,
  );
}

void _copy(Directory from, Directory to) {
  for (final entity in from.listSync()) {
    final name = pathlib.basename(entity.path);
    if (_skipped.contains(name)) continue;
    final target = pathlib.join(to.path, name);
    if (entity is Directory) {
      _copy(entity, Directory(target)..createSync());
    } else if (entity is File) {
      entity.copySync(target);
    }
  }
}

/// Runs [command] in [dir]; throws [ProcessException] with its output when it fails.
Future<ProcessResult> run(Directory dir, List<String> command) async {
  final result = await Process.run(
    command.first,
    command.skip(1).toList(),
    workingDirectory: dir.path,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      command.first,
      command.skip(1).toList(),
      '${result.stdout}${result.stderr}',
      result.exitCode,
    );
  }
  return result;
}
