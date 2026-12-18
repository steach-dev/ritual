import 'dart:io';

import 'package:args/command_runner.dart';

/// The `--project <dir>` option every project command takes (default: the current folder).
mixin ProjectOption on Command<int> {
  void addProjectOption() => argParser.addOption(
    'project',
    defaultsTo: '.',
    help: 'Project directory.',
  );

  Directory get projectRoot => Directory(argResults!.option('project')!);

  /// [projectRoot], or the folder given as the only positional argument (the older form, kept
  /// for `init`, `doctor` and `index`).
  Directory get projectRootOrArgument => argResults!.rest.isEmpty
      ? projectRoot
      : Directory(argResults!.rest.first);
}
