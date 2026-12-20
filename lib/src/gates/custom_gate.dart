import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ritual_cli/src/config/custom_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';

const _tailLines = 15;

typedef _GateFailure = ({
  CustomGateConfig gate,
  int exitCode,
  bool timedOut,
  String tail,
});

/// G13: runs user-configured deterministic shell commands from `gates.custom` in `ritual.yaml`.
class CustomGatesGate implements Gate {
  const CustomGatesGate();

  @override
  GateId get id => GateId.custom;

  @override
  Future<GateResult> run(GateContext context) async {
    final gates = context.config.customGates;
    if (gates.isEmpty) {
      return GateResult(id, Verdict.skip, detail: 'no custom gates');
    }
    final failed = <_GateFailure>[];
    for (final gate in gates) {
      final result = await _runOne(context.root, gate);
      if (result.exitCode != 0) failed.add(result);
    }
    if (failed.isEmpty) return GateResult(id, Verdict.pass);
    final blocking = failed.any((item) => item.gate.blocking);
    return GateResult(
      id,
      blocking ? Verdict.fail : Verdict.warn,
      detail: [
        'GATE custom ${blocking ? 'FAILED' : 'WARNING'} '
            '(${failed.length} of ${gates.length})',
        for (final item in failed) ...[
          '- ${item.gate.name} (${item.gate.run}): '
              '${item.timedOut ? 'timed out after ${item.gate.timeoutSeconds}s' : 'exit ${item.exitCode}'}',
          if (item.tail.isNotEmpty)
            for (final line in const LineSplitter().convert(item.tail))
              '    $line',
        ],
      ].join('\n'),
      failures: [
        for (final item in failed)
          if (item.gate.blocking)
            (
              gate: id,
              file: item.gate.name,
              code: item.timedOut ? 'timeout' : 'exit_${item.exitCode}',
            ),
      ],
    );
  }
}

Future<_GateFailure> _runOne(Directory root, CustomGateConfig gate) async {
  final (program, args) = Platform.isWindows
      ? ('cmd', ['/c', gate.run])
      : ('sh', ['-c', gate.run]);
  final process = await Process.start(
    program,
    args,
    workingDirectory: root.path,
  );
  final stdoutFuture = process.stdout.transform(utf8.decoder).join();
  final stderrFuture = process.stderr.transform(utf8.decoder).join();
  var timedOut = false;
  final exitCode = await process.exitCode.timeout(
    Duration(seconds: gate.timeoutSeconds),
    onTimeout: () {
      timedOut = true;
      process.kill(ProcessSignal.sigkill);
      return -1;
    },
  );
  final combined = '${await stdoutFuture}\n${await stderrFuture}'.trim();
  final lines = combined.isEmpty
      ? const <String>[]
      : const LineSplitter().convert(combined);
  final tail = lines
      .skip(lines.length > _tailLines ? lines.length - _tailLines : 0)
      .join('\n');
  return (gate: gate, exitCode: exitCode, timedOut: timedOut, tail: tail);
}
