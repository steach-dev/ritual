import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/cli.dart';

Future<void> main(List<String> args) async {
  try {
    exitCode = await buildCli().run(args) ?? 0;
  } on UsageException catch (e) {
    stderr.writeln(e);
    exitCode = 64;
  }
}
