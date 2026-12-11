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
}
