import 'dart:io';

import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/contract/contract_check.dart';
import 'package:ritual_cli/src/design/design_system.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/base_checkout.dart';
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/gates/codegen_gate.dart';
import 'package:ritual_cli/src/gates/compose.dart';
import 'package:ritual_cli/src/gates/custom_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/guard_gate.dart';
import 'package:ritual_cli/src/gates/layers_gate.dart';
import 'package:ritual_cli/src/gates/live_gate.dart';
import 'package:ritual_cli/src/gates/live_launcher.dart';
import 'package:ritual_cli/src/gates/probe_gate.dart';
import 'package:ritual_cli/src/gates/review_gates.dart';
import 'package:ritual_cli/src/gates/rewrite_gates.dart';
import 'package:ritual_cli/src/gates/sweep_gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/run/run_state.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

const _invalidContractExitCode = 65; // EX_DATAERR
const _noInputExitCode = 66; // EX_NOINPUT

/// What `ritual verify` decided: every gate's result, in run order.
class VerifyReport {
  const VerifyReport(this.results);

  final List<GateResult> results;

  /// Any gate failed (core blocking gate or quality check enforced as `block`).
  bool get blocked => results.any((result) => result.verdict == Verdict.fail);

  /// One-line scorecard summarizing the outcome, warnings, and total gate time.
  String get summary {
    if (blocked) {
      final failed = [
        for (final result in results)
          if (result.verdict == Verdict.fail)
            '${result.failures.isEmpty ? 1 : result.failures.length} '
                '${result.gate.name} (${result.gate.number})',
      ];
      return 'BLOCKED: ${failed.join(', ')} — fix the failing gates.';
    }
    final passed = results
        .where((result) => result.verdict == Verdict.pass)
        .length;
    final warnings = results
        .where((result) => result.verdict == Verdict.warn)
        .length;
    final elapsedMs = results.fold<int>(
      0,
      (sum, result) => sum + result.duration.inMilliseconds,
    );
    final elapsed = elapsedMs >= 1000
        ? '${(elapsedMs / 1000).toStringAsFixed(1)}s'
        : '${elapsedMs}ms';
    final warnLabel = warnings == 1 ? '1 warning' : '$warnings warnings';
    return 'Ready for review ($passed passed, $warnLabel, $elapsed).';
  }

  /// Formats one row of the gate table (with inline skip reason when skipped).
  static String row(GateResult result) {
    final base =
        '${result.gate.number.padRight(4)}'
        '${result.gate.name.padRight(9)}${result.verdict.name}';
    return result.verdict == Verdict.skip && result.detail.isNotEmpty
        ? '$base (${result.detail})'
        : base;
  }

  /// The gate table (unless [includeTable] is false), then details of failed/warned gates.
  String toText({bool includeTable = true}) => [
    if (includeTable)
      for (final result in results) row(result),
    for (final result in results)
      if ((result.verdict == Verdict.fail || result.verdict == Verdict.warn) &&
          result.detail.isNotEmpty) ...[
        '',
        result.detail,
      ],
    '',
    summary,
  ].join('\n');

  /// The same result as data, for agents: each gate in the shape `state.json` records it.
  Map<String, Object?> toJson() => {
    'blocked': blocked,
    'summary': summary,
    'gates': [for (final result in results) GateRecord.of(result).toJson()],
  };
}

/// Optional settings for [runGatesOn].
class GateRunOptions {
  const GateRunOptions({
    this.contract,
    this.baseline,
    this.loadBaseline,
    this.report,
    this.fix = false,
    this.affected = false,
    this.onGate,
  });

  final Contract? contract;
  final AnalyzerBaseline? baseline;
  final Future<AnalyzerBaseline> Function()? loadBaseline;
  final TestReport? report;
  final bool fix;
  final bool affected;
  final void Function(GateResult result)? onGate;
}

/// Settings for [verify].
class VerifyOptions {
  const VerifyOptions({
    this.base = 'HEAD',
    this.taskId,
    this.fix = false,
    this.affected = false,
    this.onGate,
  });

  final String base;
  final String? taskId;
  final bool fix;
  final bool affected;
  final void Function(GateResult result)? onGate;
}

/// Runs the gates on the working tree of [root] against git ref [VerifyOptions.base]; with
/// [VerifyOptions.taskId], the task's contract supplies the scope, the acceptance criteria,
/// and which gates run. Read-only by default; pass [VerifyOptions.fix] to apply formatting
/// and `dart fix`, and [VerifyOptions.affected] for fast interactive verification.
Future<VerifyReport> verify(
  Directory root, {
  VerifyOptions options = const VerifyOptions(),
}) async {
  final project = openProject(root);
  return VerifyReport(
    await runGatesOn(
      project,
      base: options.base,
      options: GateRunOptions(
        contract: options.taskId == null
            ? null
            : loadContract(project, options.taskId!),
        fix: options.fix,
        affected: options.affected,
        onGate: options.onGate,
      ),
    ),
  );
}

/// Every gate for [options] on [project]'s working tree against git ref [base].
Future<List<GateResult>> runGatesOn(
  OpenProject project, {
  required String base,
  GateRunOptions options = const GateRunOptions(),
}) async {
  final toolchain = Toolchain.resolve(project.root);
  final context = GateContext(
    root: project.root,
    config: project.config,
    toolchain: toolchain,
    changes: await _changes(project.root, base),
    baseline: options.baseline,
    loadBaseline:
        options.loadBaseline ?? () => analyzerBaselineAt(project, base),
    reloadChanges: () => _changes(project.root, base),
    parser: project.parser,
    scope: options.contract?.scope,
    fix: options.fix,
    affected: options.affected,
  );
  return runGates(
    context,
    _gates(
      project,
      toolchain,
      options.contract,
      options.report ?? TestReport(),
    ),
    onGate: options.onGate,
  );
}

/// The change against [base]; git's complaint (not a repository, unknown ref) as an error.
Future<ChangeSet> _changes(Directory root, String base) async {
  try {
    return await ChangeSet.fromGit(root, base, packages: taskPackages(root));
  } on ProcessException catch (error) {
    throw ProjectUnavailable(
      'git: ${error.message.trim().split('\n').first}',
      _noInputExitCode,
    );
  }
}

/// The validated contract of task [taskId]; throws [ProjectUnavailable] when it is missing or
/// invalid.
Contract loadContract(OpenProject project, String taskId) {
  final file = contractFile(project.root, taskId);
  if (!file.existsSync()) {
    throw ProjectUnavailable('No contract at ${file.path}.', _noInputExitCode);
  }
  final (:contract, :errors) = checkContractText(
    file.readAsStringSync(),
    project,
  );
  if (contract == null || errors.isNotEmpty) {
    throw ProjectUnavailable(
      'Contract $taskId is invalid:\n${errors.join('\n')}',
      _invalidContractExitCode,
    );
  }
  return contract;
}

/// Every gate in run order (ARCHITECTURE §3.8), narrowed to the contract's `gates` list.
List<Gate> _gates(
  OpenProject project,
  Toolchain toolchain,
  Contract? contract,
  TestReport report,
) {
  final catalog = DesignCatalog.of(project.config, project.index);
  final gates = <Gate>[
    const GuardGate(),
    CodegenGate(codegenCommand(project.profile, project.config, toolchain)),
    const FormatGate(),
    const FixGate(),
    const AnalyzeGate(),
    const LayersGate(),
    if (project.profile.usesServerpod)
      ComposeGate(TestsGate(TestRunner.of(project.profile), report))
    else
      TestsGate(TestRunner.of(project.profile), report),
    ContractGate(contract?.acceptance ?? const [], report),
    SweepGate(
      project.profile,
      contract?.uiTargets ?? const [],
      contract?.acceptance ?? const [],
      report,
    ),
    ProbesGate(
      project.profile,
      contract?.probes ?? const [],
      contract?.httpProbes ?? const [],
    ),
    ReuseGate(catalog),
    StyleGate(project.profile, catalog),
    LiveGate(project.profile, contract?.uiTargets ?? const [], launchLiveApp),
    const CustomGatesGate(),
  ];
  final chosen = contract?.gates;
  return chosen == null
      ? gates
      : [
          for (final gate in gates)
            if (chosen.contains(gate.id)) gate,
        ];
}

/// The analyzer's diagnostics at [base].
Future<AnalyzerBaseline> analyzerBaselineAt(
  OpenProject project,
  String base,
) async {
  final toolchain = Toolchain.resolve(project.root);
  try {
    return await withBaseCheckout(project.root, base, toolchain, (copy) async {
      try {
        return AnalyzerBaseline(await analyzeProject(copy, toolchain));
      } on ToolRunFailed {
        return AnalyzerBaseline.empty; // The current run reports the toolchain.
      }
    });
  } on ProjectUnavailable {
    return AnalyzerBaseline.empty;
  }
}
