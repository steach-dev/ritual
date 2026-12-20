import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/compose.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// Why a probe failed, with its fingerprint code.
enum ProbeIssue {
  wrongExit('wrong_exit'),
  stdoutMissing('stdout_missing'),
  noServer('server_not_started'),
  wrongStatus('wrong_status'),
  jsonMismatch('json_mismatch'),
  bodyMissing('body_missing'),
  serverError('server_error');

  const ProbeIssue(this.code);
  final String code;
}

typedef _Problem = ({String probe, ProbeIssue issue, String message});

/// How long a server gets to answer its first request (§3.11).
const _startTimeout = Duration(seconds: 60);
const _commandTimeout = Duration(seconds: 60);
const _requestTimeout = Duration(seconds: 30);
const _stopTimeout = Duration(seconds: 5);
const _pollInterval = Duration(milliseconds: 200);
const _logTailLines = 40;

/// Server log lines that mean a handler threw, even when the status matched.
final _uncaught = RegExp(
  'Error thrown by handler|Unhandled exception|Uncaught',
);

/// G9: each command probe runs and must exit and print as the contract says; for HTTP probes the
/// server is started on a free port, every request must answer with the expected status and
/// JSON, and the server log must show no uncaught error. The log tail goes into the digest.
class ProbesGate implements Gate {
  const ProbesGate(
    this.profile,
    this.probes,
    this.httpProbes, {
    this.docker = const ['docker'],
  });

  /// The command that runs `compose`, for Serverpod's database and cache.
  final List<String> docker;

  final ProjectProfile profile;
  final List<CommandProbe> probes;
  final List<HttpProbe> httpProbes;

  @override
  GateId get id => GateId.probes;

  @override
  Future<GateResult> run(GateContext context) async {
    if (probes.isEmpty && httpProbes.isEmpty) {
      return GateResult(id, Verdict.skip, detail: 'no probes');
    }
    final log = StringBuffer();
    final problems = [
      for (final probe in probes) ...await _runCommand(context.root, probe),
      if (httpProbes.isNotEmpty) ...await _runServer(context, log),
    ];
    if (problems.isEmpty) return GateResult(id, Verdict.pass);
    final tail = const LineSplitter().convert('$log');
    return GateResult(
      id,
      Verdict.fail,
      detail: [
        'GATE probes FAILED (${problems.length})',
        for (final problem in problems)
          '- ${problem.probe}: ${problem.message}',
        if (tail.isNotEmpty) ...[
          'server log (last $_logTailLines lines):',
          ...tail.skip(tail.length - _logTailLines.clamp(0, tail.length)),
        ],
      ].join('\n'),
      failures: [
        for (final problem in problems)
          (gate: id, file: problem.probe, code: problem.issue.code),
      ],
    );
  }

  /// Serves and probes the project; a Serverpod server needs its compose services up first.
  Future<List<_Problem>> _runServer(
    GateContext context,
    StringBuffer log,
  ) async {
    if (!profile.usesServerpod) return _serve(context, log);
    var problems = <_Problem>[];
    final failure = await withCompose(
      context.root,
      () async => problems = await _serve(context, log),
      docker: docker,
    );
    return failure == null
        ? problems
        : [(probe: 'server', issue: ProbeIssue.noServer, message: failure)];
  }

  Future<List<_Problem>> _serve(GateContext context, StringBuffer log) async {
    final start = await _startCommand(context, log);
    if (start == null) {
      return [
        (probe: 'server', issue: ProbeIssue.noServer, message: '$log'.trim()),
      ];
    }
    final port = await _freePort();
    final server = await Process.start(
      start.first,
      start.skip(1).toList(),
      workingDirectory: context.root.path,
      runInShell: needsShell(start.first),
      environment: {
        profile.usesServerpod ? 'SERVERPOD_API_SERVER_PORT' : 'PORT': '$port',
      },
    );
    server.stdout.transform(utf8.decoder).listen(log.write);
    server.stderr.transform(utf8.decoder).listen(log.write);
    try {
      final base = Uri.parse('http://127.0.0.1:$port');
      if (!await _answers(base.resolve(httpProbes.first.path), server)) {
        return [
          (
            probe: 'server',
            issue: ProbeIssue.noServer,
            message:
                'no answer on port $port within ${_startTimeout.inSeconds} s',
          ),
        ];
      }
      return [
        for (final probe in httpProbes) ...await _request(base, probe),
        if (_uncaught.hasMatch('$log'))
          (
            probe: 'server',
            issue: ProbeIssue.serverError,
            message: 'uncaught error in the server log',
          ),
      ];
    } finally {
      server.kill();
      await server.exitCode.timeout(
        _stopTimeout,
        onTimeout: () {
          server.kill(ProcessSignal.sigkill);
          return -1;
        },
      );
    }
  }

  /// The command that serves the project, after any build it needs; null (with the reason in
  /// [log]) when there is none.
  Future<List<String>?> _startCommand(
    GateContext context,
    StringBuffer log,
  ) async {
    final dart = context.toolchain.dart;
    if (profile.usesServerpod) {
      return [...dart, 'bin/main.dart', '--apply-migrations'];
    }
    if (profile.usesDartFrog) {
      final build = await _shell(context.root, 'dart_frog build');
      if (build.exitCode != 0) {
        log.write('dart_frog build failed:\n${build.stdout}${build.stderr}');
        return null;
      }
      return [...dart, 'build/bin/server.dart'];
    }
    // shortcut: Jaspr server mode only; static and client modes need jaspr_cli.
    final (folder, preferred, marker) = profile.usesJaspr
        ? ('lib', 'main.server.dart', 'Jaspr.initializeApp(')
        : ('bin', 'server.dart', 'serve(');
    final entry = _entry(context.root, folder, preferred, marker);
    if (entry == null) log.write('no $folder/*.dart that calls $marker');
    return entry == null ? null : [...dart, 'run', entry];
  }
}

/// `<folder>/<name>`, else the first `.dart` file there, that contains [marker].
String? _entry(Directory root, String folder, String name, String marker) {
  final directory = Directory(pathlib.join(root.path, folder));
  if (!directory.existsSync()) return null;
  final files =
      directory
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList()
        ..sort((left, right) => left.path.compareTo(right.path));
  final preferred = files.where((file) => pathlib.basename(file.path) == name);
  final entry = [
    ...preferred,
    ...files,
  ].where((file) => file.readAsStringSync().contains(marker)).firstOrNull;
  return entry == null
      ? null
      : pathlib.relative(entry.path, from: root.path).replaceAll('\\', '/');
}

Future<ProcessResult> _shell(Directory root, String command) async {
  final (program, args) = Platform.isWindows
      ? ('cmd', ['/c', command])
      : ('sh', ['-c', command]);
  final process = await Process.start(
    program,
    args,
    workingDirectory: root.path,
  );
  final stdoutFuture = process.stdout.transform(utf8.decoder).join();
  final stderrFuture = process.stderr.transform(utf8.decoder).join();
  var timedOut = false;
  final exitCode = await process.exitCode.timeout(
    _commandTimeout,
    onTimeout: () {
      timedOut = true;
      process.kill(ProcessSignal.sigkill);
      return -1;
    },
  );
  final err = await stderrFuture;
  return ProcessResult(
    process.pid,
    exitCode,
    await stdoutFuture,
    timedOut
        ? '${err.isEmpty ? '' : '$err\n'}timed out after ${_commandTimeout.inSeconds} s'
        : err,
  );
}

Future<List<_Problem>> _runCommand(Directory root, CommandProbe probe) async {
  final result = await _shell(root, probe.run);
  final label = probe.criterion == null
      ? probe.run
      : '${probe.criterion} (${probe.run})';
  final output = '${result.stdout}${result.stderr}'.trim();
  final expectedExit = probe.exitCode;
  final contains = probe.stdoutContains;
  return [
    if (expectedExit != null && result.exitCode != expectedExit)
      (
        probe: label,
        issue: ProbeIssue.wrongExit,
        message: 'exit ${result.exitCode}, expected $expectedExit\n$output',
      ),
    if (contains != null && !'${result.stdout}'.contains(contains))
      (
        probe: label,
        issue: ProbeIssue.stdoutMissing,
        message: "stdout lacks '$contains'\n$output",
      ),
  ];
}

Future<int> _freePort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

/// Polls [url] until anything answers, the server exits, or the start timeout passes.
Future<bool> _answers(Uri url, Process server) async {
  var exited = false;
  unawaited(server.exitCode.then((_) => exited = true));
  final deadline = DateTime.now().add(_startTimeout);
  final client = HttpClient();
  try {
    while (!exited && DateTime.now().isBefore(deadline)) {
      try {
        final response = await (await client.getUrl(url)).close();
        await response.drain<void>();
        return true;
      } on SocketException {
        await Future<void>.delayed(_pollInterval);
      }
    }
    return false;
  } finally {
    client.close(force: true);
  }
}

Future<List<_Problem>> _request(Uri base, HttpProbe probe) async {
  final label =
      '${probe.criterion ?? 'http'} (${probe.method.name.toUpperCase()} ${probe.path})';
  final client = HttpClient()..connectionTimeout = _requestTimeout;
  try {
    final request = await client
        .openUrl(probe.method.name.toUpperCase(), base.resolve(probe.path))
        .timeout(_requestTimeout);
    if (probe.json case final body?) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(_requestTimeout);
    final body = await response
        .transform(utf8.decoder)
        .join()
        .timeout(_requestTimeout);
    final expected = probe.jsonSubset;
    final text = probe.bodyContains;
    return [
      if (response.statusCode != probe.status)
        (
          probe: label,
          issue: ProbeIssue.wrongStatus,
          message: 'status ${response.statusCode}, expected ${probe.status}',
        ),
      if (expected != null && !_isSubset(expected, _decode(body)))
        (
          probe: label,
          issue: ProbeIssue.jsonMismatch,
          message: 'body $body lacks ${jsonEncode(expected)}',
        ),
      if (text != null && !body.contains(text))
        (
          probe: label,
          issue: ProbeIssue.bodyMissing,
          message: "body lacks '$text'",
        ),
    ];
  } finally {
    client.close(force: true);
  }
}

Object? _decode(String body) {
  try {
    return jsonDecode(body);
  } on FormatException {
    return null;
  }
}

/// Every key of [expected] is in [actual] with a matching value; lists match item by item.
bool _isSubset(Object? expected, Object? actual) => switch ((
  expected,
  actual,
)) {
  (final Map<String, Object?> want, final Map<String, Object?> have) =>
    want.entries.every(
      (entry) =>
          have.containsKey(entry.key) &&
          _isSubset(entry.value, have[entry.key]),
    ),
  (final List<Object?> want, final List<Object?> have) =>
    want.length == have.length &&
        [for (final (index, item) in want.indexed) _isSubset(item, have[index])]
            .every((matched) => matched),
  _ => expected == actual,
};
