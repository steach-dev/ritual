import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';

import '../detect/detect.dart';
import '../toolchain/toolchain.dart';

/// `ritual doctor [dir]`: prints the detected profile and toolchain as JSON.
/// Exits 1 when the toolchain doesn't satisfy the project's pubspec or lockfile SDK constraints.
class DoctorCommand extends Command<int> {
  /// [resolveToolchain] and the output sinks are injectable so tests don't depend on the
  /// machine's dart/fvm; production uses [Toolchain.resolve], stdout and stderr.
  DoctorCommand({
    Toolchain Function(Directory root) resolveToolchain = Toolchain.resolve,
    StringSink? out,
    StringSink? err,
  }) : _resolveToolchain = resolveToolchain,
       _out = out ?? stdout,
       _err = err ?? stderr;

  final Toolchain Function(Directory root) _resolveToolchain;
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
    final ProjectProfile profile;
    try {
      profile = detect(root);
    } on FileSystemException catch (error) {
      _err.writeln('${error.message}: ${error.path}');
      return 66; // EX_NOINPUT
    }
    final toolchain = _resolveToolchain(root);
    final dartVersion = await toolchain.dartVersion(root);
    final flutterVersion = profile.usesFlutter
        ? await toolchain.flutterVersion(root)
        : null;
    final problems = [
      ...sdkProblems('Dart', dartVersion, [
        profile.environment.dart,
        profile.lockSdks.dart,
      ]),
      if (profile.usesFlutter)
        ...sdkProblems('Flutter', flutterVersion, [
          profile.environment.flutter,
          profile.lockSdks.flutter,
        ]),
    ];
    _out.writeln(
      const JsonEncoder.withIndent('  ').convert({
        'profile': profile.toJson(),
        'toolchain': {
          'via': toolchain.viaFvm ? 'fvm' : 'path',
          'fvm': toolchain.fvmVersion,
          'dart': dartVersion,
          'flutter': flutterVersion,
          'problems': problems,
        },
      }),
    );
    return problems.isEmpty ? 0 : 1;
  }
}
