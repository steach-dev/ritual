import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/audit/audit.dart';
import 'package:ritual_cli/src/commands/project_option.dart';
import 'package:ritual_cli/src/project.dart';

/// `ritual audit`: scans the entire codebase for pre-existing layer, custom-rule, style,
/// quality, and test-coverage debt.
class AuditCommand extends Command<int> with ProjectOption {
  AuditCommand({StringSink? out, StringSink? err})
    : _out = out ?? stdout,
      _err = err ?? stderr {
    addProjectOption();
    argParser
      ..addFlag(
        'json',
        negatable: false,
        help: 'Print the audit report as JSON.',
      )
      ..addFlag(
        'fail-on-debt',
        negatable: false,
        help: 'Exit 1 when any debt findings are reported.',
      );
  }

  final StringSink _out;
  final StringSink _err;

  @override
  final name = 'audit';
  @override
  final description =
      'Audit the full codebase for layer, rule, style, quality, and test debt.';

  @override
  Future<int> run() async {
    final asJson = argResults!.flag('json');
    final failOnDebt = argResults!.flag('fail-on-debt');
    try {
      final report = auditProject(projectRoot);
      _out.writeln(
        asJson
            ? const JsonEncoder.withIndent('  ').convert(report.toJson())
            : report.toText(),
      );
      return failOnDebt && report.hasDebt ? 1 : 0;
    } on ProjectUnavailable catch (error) {
      _err.writeln(error.message);
      return error.exitCode;
    }
  }
}
