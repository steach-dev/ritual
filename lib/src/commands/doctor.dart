import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';

import 'package:ritual_cli/src/commands/project_option.dart';
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/config/config_file.dart';
import 'package:ritual_cli/src/config/config_reader.dart';
import 'package:ritual_cli/src/doctor/doctor.dart';
import 'package:ritual_cli/src/doctor/external_tool.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// `ritual doctor [--project <dir>]`: prints the detected profile and toolchain as JSON.
/// Exits 1 when the toolchain doesn't satisfy the project's pubspec or lockfile SDK constraints.
class DoctorCommand extends Command<int> with ProjectOption {
  /// [_resolveToolchain], [_hasTool] and the output sinks are injectable so tests don't depend on the
  /// machine's dart/fvm; production uses [Toolchain.resolve], stdout and stderr.
  DoctorCommand({
    Toolchain Function(Directory root) resolveToolchain = Toolchain.resolve,
    bool Function(String executable) hasTool = isOnPath,
    StringSink? out,
    StringSink? err,
  }) : _resolveToolchain = resolveToolchain,
       _hasTool = hasTool,
       _out = out ?? stdout,
       _err = err ?? stderr {
    addProjectOption();
    argParser.addFlag(
      'json',
      negatable: false,
      help: 'Print the full detected profile and toolchain as JSON.',
    );
  }

  final Toolchain Function(Directory root) _resolveToolchain;
  final bool Function(String executable) _hasTool;
  final StringSink _out;
  final StringSink _err;

  @override
  final name = 'doctor';
  @override
  final description = 'Check the detected project profile, SDKs, and tools.';
  @override
  String get invocation => 'ritual doctor [--project <dir>] [--json]';

  @override
  Future<int> run() async {
    final root = projectRootOrArgument;
    final DoctorReport report;
    try {
      report = await diagnose(
        root,
        _resolveToolchain(root),
        hasTool: _hasTool,
        runner: switch (loadConfig(root)) {
          ConfigLoaded(:final config) => config.runner.kind,
          _ => RunnerKind.claudeCode,
        },
      );
    } on FileSystemException catch (error) {
      _err.writeln('${error.message}: ${error.path}');
      return 66; // EX_NOINPUT
    }
    _out.writeln(
      argResults!.flag('json')
          ? const JsonEncoder.withIndent('  ').convert(report.toJson())
          : report.toText(),
    );
    return report.healthy ? 0 : 1;
  }
}
