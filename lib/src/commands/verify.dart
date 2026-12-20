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
        'fix',
        negatable: false,
        help:
            'Apply dart format and dart fix to changed files (default is read-only).',
      )
      ..addFlag(
        'affected',
        negatable: false,
        help:
            'Run only tests affected by changes and skip cold dart fix checks.',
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
    final asJson = argResults!.flag('json');
    final streamRows = !asJson && _out == stdout && stdout.hasTerminal;
    try {
      final report = await verify(
        projectRoot,
        options: VerifyOptions(
          base: argResults!.option('base')!,
          taskId: argResults!.option('task'),
          fix: argResults!.flag('fix'),
          affected: argResults!.flag('affected'),
          onGate: streamRows
              ? (result) => _out.writeln(VerifyReport.row(result))
              : null,
        ),
      );
      _out.writeln(
        asJson
            ? const JsonEncoder.withIndent('  ').convert(report.toJson())
            : report.toText(includeTable: !streamRows),
      );
      return report.blocked ? 1 : 0;
    } on ProjectUnavailable catch (error) {
      _err.writeln(error.message);
      return error.exitCode;
    }
  }
}
