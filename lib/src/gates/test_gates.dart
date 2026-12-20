import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/enforcement.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/base_checkout.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/review_gates.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// Which test command a project uses.
enum TestRunner {
  dart,
  flutter;

  static TestRunner of(ProjectProfile profile) =>
      profile.usesFlutter ? flutter : dart;

  List<String> command(Toolchain toolchain) => [
    ...(this == flutter ? toolchain.flutter : toolchain.dart),
    'test',
  ];
}

/// One finished test from the `--reporter json` event stream; [file] is project-relative.
class TestOutcome {
  const TestOutcome({
    required this.name,
    required this.file,
    required this.passed,
    this.error = '',
  });

  factory TestOutcome.fromJson(Map<String, Object?> json) => TestOutcome(
    name: json['name']! as String,
    file: json['file']! as String,
    passed: json['passed']! as bool,
  );

  final String name;
  final String file;
  final bool passed;
  final String error;

  /// The same outcome with its [file] seen from outside [package].
  TestOutcome under(String package) => TestOutcome(
    name: name,
    file: '$package/$file',
    passed: passed,
    error: error,
  );

  /// Name, file and result: the bundle's evidence, without the failure text.
  Map<String, Object?> toJson() => {
    'name': name,
    'file': file,
    'passed': passed,
  };
}

/// Parses `dart test`/`flutter test --reporter json` output. Skipped tests and passing hidden
/// ones (suite loading) are dropped; a suite that fails to load is a failed outcome.
List<TestOutcome> parseTestEvents(String output, Directory root) {
  final suites = <int, String>{};
  final names = <int, ({String name, int suite})>{};
  final errors = <int, StringBuffer>{};
  final outcomes = <TestOutcome>[];
  for (final line in output.split('\n').where((line) => line.startsWith('{'))) {
    final event = jsonDecode(line);
    if (_message(event) case (:final id, :final text)) {
      (errors[id] ??= StringBuffer()).writeln(text);
    }
    switch (event) {
      case {
        'type': 'suite',
        'suite': {'id': final int id, 'path': final String path},
      }:
        suites[id] = _relative(path, root);
      case {
        'type': 'testStart',
        'test': {
          'id': final int id,
          'name': final String name,
          'suiteID': final int suite,
        },
      }:
        names[id] = (name: name, suite: suite);
      case {
            'type': 'testDone',
            'testID': final int id,
            'result': final String result,
            'hidden': final bool hidden,
            'skipped': final bool skipped,
          }
          when !skipped && !(hidden && result == 'success'):
        if (names[id] case (:final name, :final suite)) {
          outcomes.add(
            TestOutcome(
              name: name,
              file: suites[suite] ?? '',
              passed: result == 'success',
              error: '${errors[id] ?? ''}'.trim(),
            ),
          );
        }
    }
  }
  return outcomes;
}

/// `dart test` and `flutter test` exit with this when no test was selected.
const _noTestsExitCode = 79;

/// The outcomes of a finished test command. An error exit with no failed test means the run
/// itself broke (SDK constraint, pub get), not that everything passed.
List<TestOutcome> testOutcomes(
  List<String> command,
  ProcessResult result,
  Directory root,
) {
  final outcomes = parseTestEvents('${result.stdout}', root);
  final broke =
      result.exitCode != 0 &&
      result.exitCode != _noTestsExitCode &&
      outcomes.every((test) => test.passed);
  if (broke) throw ToolRunFailed(command, result);
  return outcomes;
}

/// A test's error, or its printed output: Flutter prints the exception (overflow, failed
/// expectation) before the error event, which only says "see the logs above".
({int id, String text})? _message(Object? event) => switch (event) {
  {'type': 'error', 'testID': final int id, 'error': final String text} ||
  {
    'type': 'print',
    'testID': final int id,
    'message': final String text,
  } => (id: id, text: text),
  _ => null,
};

String _relative(String path, Directory root) {
  final absolute = pathlib.isAbsolute(path)
      ? path
      : pathlib.join(root.path, path);
  return pathlib.relative(absolute, from: root.path).replaceAll('\\', '/');
}

/// What G6 ran, for G7 to map criteria onto; null until G6 has run.
class TestReport {
  List<TestOutcome>? outcomes;

  /// Files the change touched. Only their tests are evidence for a criterion, so a test left by
  /// an earlier task with the same criterion id cannot prove this one.
  Set<String> touched = const {};

  /// The tests that prove [criterion]: named after it, in a file the change touched.
  List<TestOutcome> evidence(Criterion criterion) => criterionTests(criterion, [
    for (final test in outcomes ?? const <TestOutcome>[])
      if (touched.contains(test.file)) test,
  ]).toList();
}

/// Failing tests are rerun one by one for flake detection, at most this many.
const _maxReruns = 5;

typedef _Run = ({
  List<TestOutcome> outcomes,
  List<TestOutcome> failed,
  List<TestOutcome> flaky,
  List<TestOutcome> old,
});

/// Absolute paths and numbers differ between two runs of the same failure.
final _volatile = RegExp(r'(?:file://)?(?:/|[A-Za-z]:[\\/])\S+|\d+');

String _shape(TestOutcome test) => test.error.replaceAll(_volatile, '#');

/// G6: the tests affected by the change first, then the full suite once they pass. A test that
/// fails and then passes on its rerun is flaky, and one that fails the same way on the base
/// commit was already broken: both are reported, not failed.
class TestsGate implements Gate {
  TestsGate(this.runner, this.report);

  final TestRunner runner;
  final TestReport report;

  @override
  GateId get id => GateId.tests;

  @override
  Future<GateResult> run(GateContext context) async {
    // A Serverpod task also covers its client and app packages, each with its own suite.
    final packages = [
      for (final package in taskPackages(context.root))
        if (_hasTests(pathlib.join(context.root.path, package, 'test')))
          package,
    ];
    if (packages.isEmpty) {
      return GateResult(id, Verdict.skip, detail: 'no test/ folder');
    }
    report.touched = context.changes.paths;
    final affected = _affectedTests(context);
    final earlierFlaky = <TestOutcome>[];
    if (affected.isNotEmpty) {
      final first = await _runWithRerun(context, affected);
      if (first.failed.isNotEmpty) return _result(first, 'affected tests');
      if (context.affected) {
        return _result(
          first,
          'affected tests',
          untested: await _untestedNewPublicApi(context),
          untestedLevel: context.config.enforcement.levelFor(
            EnforcedCheck.untestedApi,
          ),
        );
      }
      earlierFlaky.addAll(first.flaky);
    } else if (context.affected && !_pubspecChanged(context)) {
      return GateResult(id, Verdict.skip, detail: 'no affected tests');
    }
    final full = [
      for (final package in packages)
        await _runWithRerun(context, const [], package: package),
    ];
    // A flake seen in the affected run stays reported (and stays a failed outcome for G7).
    final combined = (
      outcomes: [for (final run in full) ...run.outcomes, ...earlierFlaky],
      failed: [for (final run in full) ...run.failed],
      flaky: [...earlierFlaky, for (final run in full) ...run.flaky],
      old: [for (final run in full) ...run.old],
    );
    return _result(
      combined,
      'full suite',
      untested: combined.failed.isEmpty
          ? await _untestedNewPublicApi(context)
          : const [],
      untestedLevel: context.config.enforcement.levelFor(
        EnforcedCheck.untestedApi,
      ),
    );
  }

  Future<List<IndexedSymbol>> _untestedNewPublicApi(GateContext context) async {
    final level = context.config.enforcement.levelFor(
      EnforcedCheck.untestedApi,
    );
    if (!context.config.requireTestsForNewPublicApi ||
        level == EnforcementLevel.off) {
      return const [];
    }
    final index = context.currentIndex();
    final added = await newPublicDeclarations(context, index);
    return [
      for (final symbol in added)
        if (index.testsFor(symbol.file).isEmpty) symbol,
    ];
  }

  GateResult _result(
    _Run run,
    String scope, {
    List<IndexedSymbol> untested = const [],
    EnforcementLevel untestedLevel = EnforcementLevel.warn,
  }) {
    report.outcomes = run.outcomes;
    if (run.failed.isNotEmpty) {
      return GateResult(
        id,
        Verdict.fail,
        detail: [
          'GATE tests FAILED (${run.failed.length} of ${run.outcomes.length} '
              'tests, $scope)',
          for (final test in run.failed) ...[
            '- ${test.file}: ${test.name}',
            for (final line in test.error.split('\n').take(12)) '    $line',
          ],
        ].join('\n'),
        failures: [
          for (final test in run.failed)
            (gate: id, file: test.file, code: test.name),
        ],
      );
    }
    String list(List<TestOutcome> tests) =>
        tests.map((test) => '${test.file}: ${test.name}').join('; ');
    final untestedLine = untested.isEmpty
        ? null
        : 'new public API without covering tests: '
              '${untested.map((symbol) => '${symbol.name} (${symbol.location})').join(', ')}';
    if (untested.isNotEmpty && untestedLevel == EnforcementLevel.block) {
      return GateResult(
        id,
        Verdict.fail,
        detail: 'GATE tests FAILED ($untestedLine)',
        failures: [
          for (final symbol in untested)
            (gate: id, file: symbol.file, code: 'untested_${symbol.name}'),
        ],
      );
    }
    final notes = [
      if (run.flaky.isNotEmpty)
        'flaky (failed, then passed on rerun): ${list(run.flaky)}',
      if (run.old.isNotEmpty)
        'already failing before this change: ${list(run.old)}',
      ?untestedLine,
    ];
    return notes.isEmpty
        ? GateResult(id, Verdict.pass)
        : GateResult(id, Verdict.warn, detail: notes.join('\n'));
  }

  /// Runs [files] (all when empty) in [package]; outcome files are relative to the project.
  Future<_Run> _runWithRerun(
    GateContext context,
    List<String> files, {
    String package = '.',
  }) async {
    final directory = package == '.'
        ? context.root
        : Directory(
            pathlib.normalize(pathlib.join(context.root.path, package)),
          );
    final command = package == '.'
        ? runner.command(context.toolchain)
        : TestRunner.of(detect(directory)).command(context.toolchain);
    final outcomes = await _test(directory, command, files);
    final failed = <TestOutcome>[];
    final flaky = <TestOutcome>[];
    final failing = outcomes.where((test) => !test.passed).toList();
    for (final (index, test) in failing.indexed) {
      final rerun = index < _maxReruns
          ? await _test(directory, command, [
              test.file,
              '--plain-name',
              test.name,
            ])
          : const <TestOutcome>[];
      // A rerun that selected nothing is no evidence of a flake.
      final passedOnRerun =
          rerun.isNotEmpty && rerun.every((again) => again.passed);
      (passedOnRerun ? flaky : failed).add(test);
    }
    final old = await _failingAtBase(context, package, command, failed);
    failed.removeWhere(old.contains);
    List<TestOutcome> fromProject(List<TestOutcome> tests) => package == '.'
        ? tests
        : [for (final test in tests) test.under(package)];
    return (
      outcomes: fromProject(outcomes),
      failed: fromProject(failed),
      flaky: fromProject(flaky),
      old: fromProject(old),
    );
  }

  /// The tests of [failed] that fail the same way without the change. Test files the base
  /// commit lacks, and suites that don't load, are never excused.
  Future<List<TestOutcome>> _failingAtBase(
    GateContext context,
    String package,
    List<String> command,
    List<TestOutcome> failed,
  ) async {
    if (failed.isEmpty) return const [];
    try {
      return await withBaseCheckout(
        context.root,
        context.changes.baseRef,
        context.toolchain,
        packages: [package],
        (copy) async {
          final directory = Directory(
            pathlib.normalize(pathlib.join(copy.path, package)),
          );
          final files = {
            for (final test in failed)
              if (File(pathlib.join(directory.path, test.file)).existsSync())
                test.file,
          };
          if (files.isEmpty) return const [];
          final List<TestOutcome> before;
          try {
            before = await _test(directory, command, [...files]);
          } on ToolRunFailed {
            return const []; // The base can't run, so it excuses nothing.
          }
          final broken = {
            for (final test in before)
              if (!test.passed) (test.file, test.name, _shape(test)),
          };
          return [
            for (final test in failed)
              if (broken.contains((test.file, test.name, _shape(test)))) test,
          ];
        },
      );
    } on ProjectUnavailable {
      return const []; // Unresolvable base checkout excuses nothing.
    }
  }

  Future<List<TestOutcome>> _test(
    Directory directory,
    List<String> testCommand,
    List<String> arguments,
  ) async {
    final command = [...testCommand, '--reporter', 'json', ...arguments];
    final result = await Process.run(
      command.first,
      command.skip(1).toList(),
      workingDirectory: directory.path,
      runInShell: needsShell(command.first),
    );
    return testOutcomes(command, result, directory);
  }
}

/// `flutter test` errors on a test folder without test files.
bool _hasTests(String folder) {
  final directory = Directory(folder);
  return directory.existsSync() &&
      directory
          .listSync(recursive: true)
          .any((entry) => entry.path.endsWith('_test.dart'));
}

bool _pubspecChanged(GateContext context) => context.changes.paths.any(
  (path) => pathlib.basename(path) == 'pubspec.yaml',
);

/// Changed test files plus the tests that (transitively) import a changed file.
List<String> _affectedTests(GateContext context) {
  bool isTest(String path) =>
      path.startsWith('test/') && path.endsWith('_test.dart');
  final changed = context.changes.dartFiles;
  final index = context.currentIndex();
  return {
    ...changed.where(isTest),
    for (final path in changed) ...index.testsFor(path).where(isTest),
  }.toList()..sort();
}

/// Why a test-verified criterion has no evidence, with its fingerprint code.
enum ContractGap {
  noTest('no_test'),
  testFailed('test_failed');

  const ContractGap(this.code);
  final String code;
}

/// G7: each `widget_test`/`unit_test` criterion needs at least one test named `<id>: …` in a
/// test file the change touched, and every such test passed in G6.
class ContractGate implements Gate {
  ContractGate(this.criteria, this.report);

  final List<Criterion> criteria;
  final TestReport report;

  @override
  GateId get id => GateId.contract;

  @override
  Future<GateResult> run(GateContext context) async {
    final checked = criteria.where((criterion) => criterion.verify.byTest);
    if (checked.isEmpty) {
      return GateResult(id, Verdict.skip, detail: 'no test-verified criteria');
    }
    if (report.outcomes == null) {
      return GateResult(id, Verdict.skip, detail: 'tests did not run');
    }
    final gaps = [
      for (final criterion in checked)
        if (_gap(report.evidence(criterion)) case final gap?)
          (criterion: criterion, gap: gap),
    ];
    if (gaps.isEmpty) return GateResult(id, Verdict.pass);
    return GateResult(
      id,
      Verdict.fail,
      detail: [
        'GATE contract FAILED (${gaps.length} of ${checked.length} criteria)',
        for (final (:criterion, :gap) in gaps)
          switch (gap) {
            ContractGap.noTest =>
              "- ${criterion.id}: no test named '${criterion.id}: …' in a changed "
                  'test file (${criterion.text})',
            ContractGap.testFailed =>
              '- ${criterion.id}: its test failed (${criterion.text})',
          },
      ].join('\n'),
      failures: [
        for (final (:criterion, :gap) in gaps)
          (gate: id, file: criterion.id, code: gap.code),
      ],
    );
  }
}

/// The tests that are evidence for [criterion]: its id starts the test's own name, which
/// follows its group names in the full name.
Iterable<TestOutcome> criterionTests(
  Criterion criterion,
  List<TestOutcome> outcomes,
) {
  final named = RegExp('(^| )${RegExp.escape(criterion.id)}:');
  return outcomes.where((test) => named.hasMatch(test.name));
}

ContractGap? _gap(List<TestOutcome> tests) {
  if (tests.isEmpty) return ContractGap.noTest;
  return tests.every((test) => test.passed) ? null : ContractGap.testFailed;
}
