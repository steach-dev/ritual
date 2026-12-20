import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

enum DiagnosticSeverity { error, warning, info }

/// What S4 matches diagnostics on: stable under line shifts and reformatting.
typedef DiagnosticKey = ({String file, String code, String message});

/// One `dart analyze --format=machine` diagnostic, with a project-relative [file].
class Diagnostic {
  const Diagnostic({
    required this.severity,
    required this.code,
    required this.file,
    required this.line,
    required this.column,
    required this.message,
  });

  final DiagnosticSeverity severity;
  final String code;
  final String file;
  final int line;
  final int column;
  final String message;

  DiagnosticKey get key => (file: file, code: code, message: message);

  bool get isDeprecation => isDeprecationCode(code);
}

/// Deprecated API use (`deprecated_member_use`, `…_from_same_package`): G4 fails it on added lines.
bool isDeprecationCode(String code) => code.startsWith('deprecated_member_use');

/// Parses machine-format lines (`SEVERITY|TYPE|CODE|FILE|LINE|COL|LENGTH|MESSAGE`); other
/// lines are ignored. Paths are made relative to [root] with POSIX `/` separators.
List<Diagnostic> parseMachineDiagnostics(
  String output,
  Directory root, {
  String folder = '',
}) {
  final prefixes = _rootPrefixes(root);
  return [
    for (final line in const LineSplitter().convert(output))
      if (line.split('|') case [
        final severity,
        _,
        final code,
        final file,
        final row,
        final column,
        _,
        ...final message,
      ])
        if (DiagnosticSeverity.values.asNameMap()[severity.toLowerCase()]
            case final known?)
          Diagnostic(
            severity: known,
            code: code.toLowerCase(),
            file: '$folder${_stripPrefix(file, prefixes)}',
            line: int.parse(row),
            column: int.parse(column),
            message: message.join('|'),
          ),
  ];
}

List<String> _rootPrefixes(Directory root) {
  String withSlash(String path) {
    final normalized = path.replaceAll('\\', '/');
    return normalized.endsWith('/') ? normalized : '$normalized/';
  }

  final prefixes = <String>[];
  if (root.existsSync()) {
    prefixes.add(withSlash(root.absolute.resolveSymbolicLinksSync()));
  }
  for (final candidate in [
    withSlash(root.absolute.path),
    withSlash(root.path),
  ]) {
    if (!prefixes.contains(candidate)) prefixes.add(candidate);
  }
  return prefixes;
}

String _stripPrefix(String path, List<String> prefixes) {
  final normalized = path.replaceAll('\\', '/');
  final lower = normalized.toLowerCase();
  for (final prefix in prefixes) {
    if (normalized.startsWith(prefix)) {
      return normalized.substring(prefix.length);
    }
    if (lower.startsWith(prefix.toLowerCase())) {
      return normalized.substring(prefix.length);
    }
  }
  return normalized;
}

/// Runs `dart analyze --format=machine` on [root] and the task's other packages; their files
/// are reported as `../name/…`.
Future<List<Diagnostic>> analyzeProject(
  Directory root,
  Toolchain toolchain,
) async {
  final command = [...toolchain.dart, 'analyze', '--format=machine', '.'];
  final diagnostics = <Diagnostic>[];
  for (final package in taskPackages(root)) {
    final directory = package == '.'
        ? root
        : Directory(pathlib.normalize(pathlib.join(root.path, package)));
    final result = await Process.run(
      command.first,
      command.skip(1).toList(),
      workingDirectory: directory.path,
      runInShell: needsShell(command.first),
    );
    final found = parseMachineDiagnostics(
      '${result.stdout}\n${result.stderr}',
      directory,
      folder: package == '.' ? '' : '$package/',
    );
    if (result.exitCode != 0 && found.isEmpty) {
      throw ToolRunFailed(command, result);
    }
    diagnostics.addAll(found);
  }
  return diagnostics;
}

/// Diagnostics present before a change, as a multiset of [DiagnosticKey] (spike S4).
class AnalyzerBaseline {
  AnalyzerBaseline(Iterable<Diagnostic> diagnostics) {
    for (final diagnostic in diagnostics) {
      _counts.update(diagnostic.key, (count) => count + 1, ifAbsent: () => 1);
    }
  }

  static final empty = AnalyzerBaseline(const []);

  final _counts = <DiagnosticKey, int>{};

  /// The diagnostics in [current] the baseline doesn't account for; each baseline occurrence
  /// cancels one current occurrence with the same key.
  List<Diagnostic> newIn(List<Diagnostic> current) {
    final remaining = {..._counts};
    final fresh = <Diagnostic>[];
    for (final diagnostic in current) {
      final left = remaining[diagnostic.key] ?? 0;
      if (left > 0) {
        remaining[diagnostic.key] = left - 1;
      } else {
        fresh.add(diagnostic);
      }
    }
    return fresh;
  }
}

const _digestCharLimit = 8000;
const _contextLines = 2;

/// G4: new errors and warnings fail; deprecated API use on changed lines fails at any severity.
class AnalyzeGate implements Gate {
  const AnalyzeGate();

  @override
  GateId get id => GateId.analyze;

  @override
  Future<GateResult> run(GateContext context) async {
    final current = await analyzeProject(context.root, context.toolchain);
    final hasNonInfo = current.any(
      (diagnostic) => diagnostic.severity != DiagnosticSeverity.info,
    );
    // Skip creating a base checkout when the working tree already has zero errors/warnings.
    final baseline = hasNonInfo
        ? await context.resolveBaseline()
        : AnalyzerBaseline.empty;
    final fresh = baseline.newIn(current).toSet();
    final failing = [
      for (final diagnostic in current)
        if ((fresh.contains(diagnostic) &&
                diagnostic.severity != DiagnosticSeverity.info) ||
            (diagnostic.isDeprecation &&
                context.changes
                    .addedLines(diagnostic.file)
                    .contains(diagnostic.line)))
          diagnostic,
    ];
    if (failing.isEmpty) return GateResult(id, Verdict.pass);
    return GateResult(
      id,
      Verdict.fail,
      detail: _digest(context.root, failing),
      failures: [
        for (final diagnostic in failing)
          (gate: id, file: diagnostic.file, code: diagnostic.code),
      ],
    );
  }
}

/// The digest repair sees: each diagnostic with the lines before it, capped at about 2k tokens.
String _digest(Directory root, List<Diagnostic> diagnostics) {
  final files = {for (final diagnostic in diagnostics) diagnostic.file};
  final out = StringBuffer(
    'GATE analyze FAILED (${diagnostics.length} diagnostics, ${files.length} files)\n',
  );
  for (final (index, diagnostic) in diagnostics.indexed) {
    final entry = _entry(root, diagnostic);
    if (out.length + entry.length > _digestCharLimit) {
      out.writeln('… ${diagnostics.length - index} more');
      break;
    }
    out.write(entry);
  }
  return out.toString();
}

String _entry(Directory root, Diagnostic diagnostic) {
  final out = StringBuffer(
    '${diagnostic.file}:${diagnostic.line}:${diagnostic.column} '
    '${diagnostic.severity.name} ${diagnostic.code} ${diagnostic.message}\n',
  );
  final file = File(pathlib.join(root.path, diagnostic.file));
  if (!file.existsSync()) return out.toString();
  final lines = file.readAsLinesSync();
  final first = (diagnostic.line - _contextLines).clamp(1, lines.length);
  for (
    var number = first;
    number <= diagnostic.line && number <= lines.length;
    number++
  ) {
    final marker = number == diagnostic.line ? '>' : ' ';
    out.writeln('$marker ${'$number'.padLeft(4)} | ${lines[number - 1]}');
  }
  return out.toString();
}
