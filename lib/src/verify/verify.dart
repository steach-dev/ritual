import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual/src/contract/contract.dart';
import 'package:ritual/src/contract/contract_check.dart';
import 'package:ritual/src/design/design_system.dart';
import 'package:ritual/src/detect/detect.dart';
import 'package:ritual/src/gates/analyze_gate.dart';
import 'package:ritual/src/gates/changes.dart';
import 'package:ritual/src/gates/codegen_gate.dart';
import 'package:ritual/src/gates/compose.dart';
import 'package:ritual/src/gates/gate.dart';
import 'package:ritual/src/gates/guard_gate.dart';
import 'package:ritual/src/gates/layers_gate.dart';
import 'package:ritual/src/gates/live_gate.dart';
import 'package:ritual/src/gates/live_launcher.dart';
import 'package:ritual/src/gates/probe_gate.dart';
import 'package:ritual/src/gates/review_gates.dart';
import 'package:ritual/src/gates/rewrite_gates.dart';
import 'package:ritual/src/gates/sweep_gate.dart';
import 'package:ritual/src/gates/test_gates.dart';
import 'package:ritual/src/project.dart';
import 'package:ritual/src/toolchain/toolchain.dart';

const _invalidContractExitCode = 65; // EX_DATAERR
const _noInputExitCode = 66; // EX_NOINPUT

/// What `ritual verify` decided: every gate's result, in run order.
class VerifyReport {
  const VerifyReport(this.results);

  final List<GateResult> results;

  /// A blocking gate failed: the change is not ready for review.
  bool get blocked => results.any(
    (result) => result.verdict == Verdict.fail && result.gate.blocking,
  );

  /// The gate table, then the detail of every gate that did not simply pass.
  String toText() => [
    for (final result in results)
      '${result.gate.number.padRight(4)}${result.gate.name.padRight(9)}${result.verdict.name}',
    for (final result in results)
      if (result.verdict != Verdict.pass && result.detail.isNotEmpty) ...[
        '',
        result.detail,
      ],
    '',
    if (blocked) 'BLOCKED: fix the failing gates.' else 'Ready for review.',
  ].join('\n');
}

/// Runs the gates on the working tree of [root] against git ref [base]; with [taskId], the
/// task's contract supplies the scope, the acceptance criteria, and which gates run.
/// Throws [ProjectUnavailable] for a missing project, git ref or contract, or an invalid one.
Future<VerifyReport> verify(
  Directory root, {
  String base = 'HEAD',
  String? taskId,
}) async {
  final project = openProject(root);
  return VerifyReport(
    await runGatesOn(
      project,
      base: base,
      contract: taskId == null ? null : loadContract(project, taskId),
    ),
  );
}

/// Every gate for [contract] on [project]'s working tree against git ref [base]. Pass
/// [baseline] to reuse the analyzer diagnostics at [base] across rounds, and [report] to read
/// the test outcomes afterwards.
Future<List<GateResult>> runGatesOn(
  OpenProject project, {
  required String base,
  Contract? contract,
  AnalyzerBaseline? baseline,
  TestReport? report,
}) async {
  final toolchain = Toolchain.resolve(project.root);
  final context = GateContext(
    root: project.root,
    config: project.config,
    toolchain: toolchain,
    changes: await _changes(project.root, base),
    baseline: baseline ?? await analyzerBaselineAt(project, base),
    parser: project.parser,
    scope: contract?.scope,
  );
  return runGates(
    context,
    _gates(project, toolchain, contract, report ?? TestReport()),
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
  ];
  final chosen = contract?.gates;
  return chosen == null
      ? gates
      : [
          for (final gate in gates)
            if (chosen.contains(gate.id)) gate,
        ];
}

/// The analyzer's diagnostics at [base], from a temporary git worktree that is always removed.
Future<AnalyzerBaseline> analyzerBaselineAt(
  OpenProject project,
  String base,
) async {
  final root = project.root;
  final toolchain = Toolchain.resolve(root);
  final prefix = (await _git(root, ['rev-parse', '--show-prefix'])).trim();
  final worktree = Directory.systemTemp.createTempSync('ritual_base_');
  try {
    await _git(root, ['worktree', 'add', '--detach', worktree.path, base]);
    final copy = Directory(pathlib.join(worktree.path, prefix));
    final pubGet = [
      ...(project.profile.usesFlutter ? toolchain.flutter : toolchain.dart),
      'pub', 'get', '--offline', //
    ];
    for (final package in taskPackages(copy)) {
      await Process.run(
        pubGet.first,
        pubGet.skip(1).toList(),
        workingDirectory: pathlib.join(copy.path, package),
      );
    }
    return AnalyzerBaseline(await analyzeProject(copy, toolchain));
  } finally {
    await Process.run('git', [
      'worktree',
      'remove',
      '--force',
      worktree.path,
    ], workingDirectory: root.path);
    if (worktree.existsSync()) worktree.deleteSync(recursive: true);
  }
}

Future<String> _git(Directory root, List<String> arguments) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: root.path,
  );
  if (result.exitCode != 0) {
    throw ProjectUnavailable(
      'git ${arguments.join(' ')} failed: ${result.stderr}',
      _noInputExitCode,
    );
  }
  return result.stdout as String;
}
