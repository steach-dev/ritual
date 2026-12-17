import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';

import 'package:ritual_cli/src/doctor/doctor.dart';
import 'package:ritual_cli/src/doctor/external_tool.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// `ritual doctor [dir]`: prints the detected profile and toolchain as JSON.
/// Exits 1 when the toolchain doesn't satisfy the project's pubspec or lockfile SDK constraints.
class DoctorCommand extends Command<int> {
  /// [_resolveToolchain], [_hasTool] and the output sinks are injectable so tests don't depend on the
  /// machine's dart/fvm; production uses [Toolchain.resolve], stdout and stderr.
  DoctorCommand({
    this._resolveToolchain = Toolchain.resolve,
    this._hasTool = isOnPath,
    StringSink? out,
    StringSink? err,
  }) : _out = out ?? stdout,
       _err = err ?? stderr;

  final Toolchain Function(Directory root) _resolveToolchain;
  final bool Function(String executable) _hasTool;
  final StringSink _out;
  final StringSink _err;

  @override
  final name = 'doctor';
  @override
  final description = 'Print the detected project profile and toolchain.';
  @override
  String get invocation => 'ritual doctor [project-dir]';

  @override
  Future<int> run() async {
    final root = Directory(argResults!.rest.firstOrNull ?? '.');
    final DoctorReport report;
    try {
      report = await diagnose(root, _resolveToolchain(root), hasTool: _hasTool);
    } on FileSystemException catch (error) {
      _err.writeln('${error.message}: ${error.path}');
      return 66; // EX_NOINPUT
    }
    _out.writeln(const JsonEncoder.withIndent('  ').convert(report.toJson()));
    return report.healthy ? 0 : 1;
  }
}
