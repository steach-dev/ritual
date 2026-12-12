import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:yaml/yaml.dart';

/// What a task exercises (PLAN §4.2 task mix); the report breaks results down by it.
enum TaskCategory {
  feature('feature'),
  fix('fix'),
  reuseTrap('reuse_trap'),
  codegen('codegen'),
  deprecationTrap('deprecation_trap'),
  overflowTrap('overflow_trap');

  const TaskCategory(this.id);

  final String id;
}

/// One eval task (`eval/tasks/<id>/`): the repo it runs on, its contract, the hidden acceptance
/// tests the agent never sees, and a reference solution.
class EvalTask {
  const EvalTask({
    required this.id,
    required this.repo,
    required this.category,
    required this.dir,
    required this.hiddenFiles,
    required this.referenceFiles,
  });

  final String id;

  /// Folder name under `eval/repos/`.
  final String repo;
  final TaskCategory category;
  final Directory dir;

  /// Repo-relative paths of the hidden tests (`hidden/<path>`), copied in only for scoring.
  final List<String> hiddenFiles;

  /// Repo-relative paths the reference solution writes (`reference/<path>`).
  final List<String> referenceFiles;

  File get contractFile => File(pathlib.join(dir.path, 'contract.yaml'));

  File hidden(String path) => File(pathlib.join(dir.path, 'hidden', path));

  File reference(String path) =>
      File(pathlib.join(dir.path, 'reference', path));
}

/// Every task under [tasksDir], sorted by id; a malformed task throws [FormatException] naming it.
List<EvalTask> loadTasks(Directory tasksDir) => [
  for (final dir
      in tasksDir.listSync().whereType<Directory>().toList()
        ..sort((left, right) => left.path.compareTo(right.path)))
    _load(dir),
];

EvalTask _load(Directory dir) {
  final id = pathlib.basename(dir.path);
  final file = File(pathlib.join(dir.path, 'task.yaml'));
  final yaml = file.existsSync() ? loadYaml(file.readAsStringSync()) : null;
  final repo = yaml is YamlMap ? yaml['repo'] : null;
  final category = yaml is YamlMap
      ? TaskCategory.values
            .where((value) => value.id == yaml['category'])
            .firstOrNull
      : null;
  if (repo is! String || category == null) {
    throw FormatException(
      '$id/task.yaml needs repo and a category '
      '(${TaskCategory.values.map((value) => value.id).join(', ')})',
    );
  }
  final task = EvalTask(
    id: id,
    repo: repo,
    category: category,
    dir: dir,
    hiddenFiles: _files(Directory(pathlib.join(dir.path, 'hidden'))),
    referenceFiles: _files(Directory(pathlib.join(dir.path, 'reference'))),
  );
  if (!task.contractFile.existsSync() || task.hiddenFiles.isEmpty) {
    throw FormatException(
      '$id needs contract.yaml and at least one hidden test',
    );
  }
  return task;
}

List<String> _files(Directory root) {
  if (!root.existsSync()) return const [];
  return [
    for (final file in root.listSync(recursive: true).whereType<File>())
      pathlib.posix.joinAll(
        pathlib.split(pathlib.relative(file.path, from: root.path)),
      ),
  ]..sort();
}
