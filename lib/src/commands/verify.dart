import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/project_option.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/verify/verify.dart';

/// `ritual verify`: run the gates on the current changes, print the gate table, exit 1 when a
/// blocking gate failed.
class VerifyCommand extends Command<int> with ProjectOption {
  VerifyCommand({StringSink? out, StringSink? err})
    : _out = out ?? stdout,
      _err = err ?? stderr {
    addProjectOption();
    argParser
      ..addOption(
        'base',
        defaultsTo: 'HEAD',
        help: 'Git ref the change is measured against.',
      )
      ..addOption(
        'task',
        help: "Task id: use its contract's scope, criteria and gates.",
      )
      ..addFlag(
        'json',
        negatable: false,
        help: 'Print the result as JSON instead of the gate table.',
      );
  }

  final StringSink _out;
  final StringSink _err;

  @override
  final name = 'verify';
  @override
  final description = 'Run verification gates on current changes.';

  @override
  Future<int> run() async {
    try {
      final report = await verify(
        projectRoot,
        base: argResults!.option('base')!,
        taskId: argResults!.option('task'),
      );
      _out.writeln(
        argResults!.flag('json')
            ? const JsonEncoder.withIndent('  ').convert(report.toJson())
            : report.toText(),
      );
      return report.blocked ? 1 : 0;
    } on ProjectUnavailable catch (error) {
      _err.writeln(error.message);
      return error.exitCode;
    }
  }
}
