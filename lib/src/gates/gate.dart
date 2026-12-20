import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/index/file_parser.dart';
import 'package:ritual_cli/src/index/project_index.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// The gates implemented so far, in run order (ARCHITECTURE §3.8). A blocking failure
/// skips every later gate; non-blocking gates auto-fix and report what they changed.
enum GateId {
  guard('G0', blocking: true),
  codegen('G1', blocking: true),
  format('G2', blocking: false),
  fix('G3', blocking: false),
  analyze('G4', blocking: true),
  layers('G5', blocking: true),
  tests('G6', blocking: true),
  contract('G7', blocking: true),
  sweep('G8', blocking: true),
  probes('G9', blocking: true),
  reuse('G10', blocking: false),
  style('G11', blocking: false),
  live('G12', blocking: true),
  custom('G13', blocking: true);

  const GateId(this.number, {required this.blocking});

  final String number;
  final bool blocking;
}

enum Verdict { pass, fail, warn, skip }

/// One reason a gate failed, as it enters the no-progress fingerprint.
typedef FailureKey = ({GateId gate, String file, String code});

/// What one gate decided, with the text repair sees ([detail]: digest, note, or skip reason).
class GateResult {
  const GateResult(
    this.gate,
    this.verdict, {
    this.detail = '',
    this.failures = const [],
    this.duration = Duration.zero,
  });

  final GateId gate;
  final Verdict verdict;
  final String detail;
  final List<FailureKey> failures;

  /// How long the gate ran; set by [runGates].
  final Duration duration;
}

/// Everything a gate needs to judge the working tree of [root] against its base.
class GateContext {
  GateContext({
    required this.root,
    required this.config,
    required this.toolchain,
    required ChangeSet changes,
    AnalyzerBaseline? baseline,
    required this.parser,
    this.scope,
    this.fix = false,
    this.affected = false,
    Future<AnalyzerBaseline> Function()? loadBaseline,
    Future<ChangeSet> Function()? reloadChanges,
  }) : _changes = changes,
       _baseline = baseline,
       _loadBaseline = loadBaseline,
       _reloadChanges = reloadChanges;

  final Directory root;
  final RitualConfig config;
  final Toolchain toolchain;
  ChangeSet _changes;
  AnalyzerBaseline? _baseline;
  final Future<AnalyzerBaseline> Function()? _loadBaseline;
  final Future<ChangeSet> Function()? _reloadChanges;

  /// Current working-tree changes against base (refreshed after mutating gates).
  ChangeSet get changes => _changes;

  /// Whether rewriting gates (G2 format, G3 fix) may modify files on disk.
  final bool fix;

  /// Whether gates favor fast incremental checks over whole-project scans: G3 skips cold
  /// `dart fix --dry-run` unless [fix] is set, and G6 stops after affected tests pass.
  final bool affected;

  /// Analyzer diagnostics present before the change (when already loaded).
  AnalyzerBaseline get baseline => _baseline ?? AnalyzerBaseline.empty;

  /// Lazily loads and caches the analyzer baseline when needed.
  Future<AnalyzerBaseline> resolveBaseline() async {
    if (_baseline case final loaded?) return loaded;
    final loader = _loadBaseline;
    if (loader == null) return AnalyzerBaseline.empty;
    return _baseline = await loader();
  }

  /// Refreshes [changes] after a gate modifies files on disk (G1 codegen, G2/G3 with `--fix`).
  Future<void> refreshChanges() async {
    final reload = _reloadChanges;
    if (reload != null) _changes = await reload();
  }

  /// The task's scope from its contract; null means "anything goes".
  final TaskScope? scope;

  /// Parses project files for [currentIndex].
  final FileParser parser;

  /// The index of the working tree as it is now (incremental over the saved one).
  ProjectIndex currentIndex() =>
      ProjectIndex.build(root, parser, previous: ProjectIndex.load(root));

  /// Runs the project's own `dart` (FVM-aware) in [root].
  Future<ProcessResult> dart(List<String> arguments) {
    final command = [...toolchain.dart, ...arguments];
    return Process.run(
      command.first,
      command.skip(1).toList(),
      workingDirectory: root.path,
      runInShell: needsShell(command.first),
    );
  }
}

/// A command that exited with an error and reported no result, so it checked nothing.
class ToolRunFailed implements Exception {
  ToolRunFailed(List<String> command, ProcessResult result)
    : message = [
        '`${command.join(' ')}` exited ${result.exitCode} without a result',
        ..._lastLines('${result.stdout}\n${result.stderr}'),
      ].join('\n');

  final String message;

  static Iterable<String> _lastLines(String output) {
    final lines = output.trim().split('\n');
    return lines.skip(lines.length > 12 ? lines.length - 12 : 0);
  }
}

abstract interface class Gate {
  GateId get id;
  Future<GateResult> run(GateContext context);
}

/// Runs [gates] in order; after a blocking failure the rest are skipped.
Future<List<GateResult>> runGates(
  GateContext context,
  List<Gate> gates, {
  void Function(GateResult result)? onGate,
}) async {
  final results = <GateResult>[];
  GateId? blockedBy;
  for (final gate in gates) {
    if (blockedBy != null) {
      final skipped = GateResult(
        gate.id,
        Verdict.skip,
        detail: 'after ${blockedBy.name} failed',
      );
      results.add(skipped);
      onGate?.call(skipped);
      continue;
    }
    final clock = Stopwatch()..start();
    final result = await _runGate(gate, context);
    final recorded = GateResult(
      result.gate,
      result.verdict,
      detail: result.detail,
      failures: result.failures,
      duration: clock.elapsed,
    );
    results.add(recorded);
    onGate?.call(recorded);
    if (_mayMutateFiles(gate.id, result.verdict, fix: context.fix)) {
      await context.refreshChanges();
    }
    if (result.verdict == Verdict.fail && gate.id.blocking) blockedBy = gate.id;
  }
  return results;
}

bool _mayMutateFiles(GateId id, Verdict verdict, {required bool fix}) =>
    (id == GateId.codegen && verdict == Verdict.pass) ||
    (fix &&
        (id == GateId.format || id == GateId.fix) &&
        verdict == Verdict.warn);

Future<GateResult> _runGate(Gate gate, GateContext context) async {
  try {
    return await gate.run(context);
  } on ToolRunFailed catch (error) {
    return GateResult(
      gate.id,
      Verdict.fail,
      detail: 'GATE ${gate.id.name} FAILED\n${error.message}',
      failures: [(gate: gate.id, file: '', code: 'tool_failed')],
    );
  }
}

/// Sorted, de-duplicated failure keys: equal fingerprints across repair rounds mean no progress.
List<String> fingerprint(List<GateResult> results) => {
  for (final result in results)
    for (final failure in result.failures)
      '${failure.gate.name}|${failure.file}|${failure.code}',
}.toList()..sort();
