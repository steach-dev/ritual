import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/doctor/external_tool.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';
import 'package:yaml/yaml.dart';

const _sweepTimeout = Duration(minutes: 5);

/// The wrapper G8 writes into the project for one run, then deletes.
const sweepTestPath = 'test/ritual_sweep_test.dart';

/// Why a swept test failed, with its fingerprint code.
enum SweepIssue {
  overflow('overflow'),
  accessibility('accessibility'),
  testFailed('test_failed');

  const SweepIssue(this.code);
  final String code;

  static SweepIssue of(String error) => error.contains('overflowed by')
      ? overflow
      : error.contains('accessibility:')
      ? accessibility
      : testFailed;
}

/// G8 (Flutter, `ui_targets` set): reruns the widget tests behind the UI targets and the
/// `widget_test` criteria on every sweep surface (size × text scale) with real fonts, failing on
/// layout overflow and on the tap-target, label and contrast guidelines (spike S1).
class SweepGate implements Gate {
  SweepGate(this.profile, this.uiTargets, this.criteria, this.report);

  final ProjectProfile profile;
  final List<UiTarget> uiTargets;
  final List<Criterion> criteria;

  /// G6's outcomes: where the criterion tests live.
  final TestReport report;

  @override
  GateId get id => GateId.sweep;

  @override
  Future<GateResult> run(GateContext context) async {
    final reason = !profile.usesFlutter
        ? 'not a Flutter project'
        : profile.traits.contains(ProjectTrait.flameGame)
        ? 'Flame game project'
        : uiTargets.isEmpty && !context.config.ui.autoSweep
        ? 'no ui_targets'
        : null;
    if (reason != null) return GateResult(id, Verdict.skip, detail: reason);
    final files = uiTargets.isEmpty
        ? _autoSweptTests(context)
        : _sweptTests(context);
    if (files.isEmpty) {
      return GateResult(
        id,
        Verdict.skip,
        detail: uiTargets.isEmpty
            ? 'no changed widget tests'
            : 'no widget tests cover the ui_targets',
      );
    }
    final failed = [
      for (final outcome in await _sweep(context, files))
        if (!outcome.passed) outcome,
    ];
    if (failed.isEmpty) return GateResult(id, Verdict.pass);
    return GateResult(
      id,
      Verdict.fail,
      detail: [
        'GATE sweep FAILED (${failed.length} test run(s))',
        for (final outcome in failed)
          '- ${outcome.name}: ${_keyLine(outcome.error)}',
      ].join('\n'),
      failures: [
        for (final outcome in failed)
          (
            gate: id,
            file: outcome.name,
            code: SweepIssue.of(outcome.error).code,
          ),
      ],
    );
  }

  /// Zero-contract auto-sweep: changed widget tests plus widget tests covering changed widgets.
  List<String> _autoSweptTests(GateContext context) {
    final index = context.currentIndex();
    final changed = context.changes.dartFiles;
    final direct = [
      for (final path in changed)
        if (path.startsWith('test/') &&
            path.endsWith('_test.dart') &&
            path != sweepTestPath &&
            _isWidgetTestFile(context.root, path))
          path,
    ]..sort();
    final widgetFiles = {
      for (final symbol in index.symbols)
        if (symbol.kind == SymbolKind.widget) symbol.file,
    };
    final affected = {
      for (final path in changed)
        if (path.startsWith('lib/') &&
            (widgetFiles.contains(path) || _definesState(context.root, path)))
          for (final testFile in index.testsFor(path))
            if (testFile != sweepTestPath &&
                !direct.contains(testFile) &&
                _isWidgetTestFile(context.root, testFile))
              testFile,
    }.toList()..sort();
    final maxFiles = context.affected
        ? context.config.ui.maxAutoSweepFiles.clamp(1, 3)
        : context.config.ui.maxAutoSweepFiles;
    return [...direct, ...affected].take(maxFiles).toList();
  }

  /// Test files of the `widget_test` criteria, plus the tests covering existing UI targets.
  List<String> _sweptTests(GateContext context) {
    final index = context.currentIndex();
    final targets = {
      for (final target in uiTargets)
        if (!target.isNew) target.name,
    };
    return {
          for (final criterion in criteria)
            if (criterion.verify == CriterionCheck.widgetTest)
              for (final test in report.evidence(criterion)) test.file,
          for (final symbol in index.symbols)
            if (symbol.kind == SymbolKind.widget &&
                targets.contains(symbol.name))
              ...index.testsFor(symbol.file),
        }
        .where((file) => file.startsWith('test/') && file != sweepTestPath)
        .toList()
      ..sort();
  }

  Future<List<TestOutcome>> _sweep(
    GateContext context,
    List<String> files,
  ) async {
    final fonts = _projectFonts(context.root);
    if (!context.config.ui.isolatePerFile || files.length <= 1) {
      return _sweepBatch(context, files, fonts);
    }
    return [
      for (final file in files) ...await _sweepBatch(context, [file], fonts),
    ];
  }

  Future<List<TestOutcome>> _sweepBatch(
    GateContext context,
    List<String> files,
    Map<String, List<String>> fonts,
  ) async {
    final wrapper = File(pathlib.join(context.root.path, sweepTestPath))
      ..writeAsStringSync(
        sweepWrapper(
          files,
          context.config.ui.surfaces,
          fonts,
          guidelines: context.config.ui.guidelines,
        ),
      );
    try {
      final command = [
        ...TestRunner.flutter.command(context.toolchain),
        '--reporter', 'json', sweepTestPath, //
      ];
      final result = await _runWithTimeout(
        command,
        workingDirectory: context.root.path,
      );
      return testOutcomes(command, result, context.root);
    } finally {
      if (wrapper.existsSync()) wrapper.deleteSync();
    }
  }
}

Future<ProcessResult> _runWithTimeout(
  List<String> command, {
  required String workingDirectory,
}) async {
  final flutterRoot = _resolveFlutterRoot();
  final process = await Process.start(
    command.first,
    command.skip(1).toList(),
    workingDirectory: workingDirectory,
    runInShell: needsShell(command.first),
    environment: flutterRoot == null ? null : {'FLUTTER_ROOT': flutterRoot},
  );
  final stdoutFuture = process.stdout.transform(utf8.decoder).join();
  final stderrFuture = process.stderr.transform(utf8.decoder).join();
  final exitCode = await process.exitCode.timeout(
    _sweepTimeout,
    onTimeout: () {
      process.kill(ProcessSignal.sigkill);
      return -1;
    },
  );
  return ProcessResult(
    process.pid,
    exitCode,
    await stdoutFuture,
    await stderrFuture,
  );
}

String? _resolveFlutterRoot() {
  final existing = Platform.environment['FLUTTER_ROOT'];
  if (existing != null && existing.isNotEmpty) return existing;
  final binary = findOnPath('flutter');
  if (binary == null) return null;
  final resolved = File(binary).resolveSymbolicLinksSync();
  final binDir = pathlib.dirname(resolved);
  return pathlib.basename(binDir).toLowerCase() == 'bin'
      ? pathlib.dirname(binDir)
      : null;
}

bool _isWidgetTestFile(Directory root, String path) {
  final file = File(pathlib.join(root.path, path));
  if (!file.existsSync()) return false;
  final text = file.readAsStringSync();
  return text.contains('package:flutter_test/flutter_test.dart') &&
      text.contains('testWidgets(');
}

bool _definesState(Directory root, String path) {
  final file = File(pathlib.join(root.path, path));
  if (!file.existsSync()) return false;
  return file.readAsStringSync().contains('extends State<');
}

/// The line of a failure that says what broke (the overflow, the guideline, the expectation).
String _keyLine(String error) {
  final lines = error.split('\n').map((line) => line.trim());
  return lines.firstWhere(
    (line) =>
        line.contains('overflowed by') ||
        line.startsWith('accessibility:') ||
        line.startsWith('Expected:'),
    orElse: () => lines.firstWhere(
      (line) => line.isNotEmpty && !line.startsWith('══'),
      orElse: () => 'failed',
    ),
  );
}

/// Family → font asset paths from the pubspec's `flutter: fonts:` section.
Map<String, List<String>> _projectFonts(Directory root) {
  final pubspec = loadYaml(
    File(pathlib.join(root.path, 'pubspec.yaml')).readAsStringSync(),
  );
  final fonts = switch (pubspec) {
    {'flutter': {'fonts': final YamlList fonts}} => fonts,
    _ => YamlList(),
  };
  return {
    for (final font in fonts)
      if (font case {
        'family': final String family,
        'fonts': final YamlList files,
      })
        family: [
          for (final file in files)
            if (file case {'asset': final String asset}) asset,
        ],
  };
}

/// The generated test: imports each swept test file and reruns its `main()` once per surface.
String sweepWrapper(
  List<String> files,
  List<Surface> surfaces,
  Map<String, List<String>> projectFonts, {
  List<SweepGuideline> guidelines = SweepGuideline.values,
}) {
  final aliases = [
    for (final (index, file) in files.indexed)
      (alias: 'sweep$index', file: pathlib.posix.relative(file, from: 'test')),
  ];
  return _template
      .replaceFirst(
        '/*imports*/',
        [
          for (final (:alias, :file) in aliases)
            'import ${_dartString(file)} as $alias;',
        ].join('\n'),
      )
      .replaceFirst(
        '/*surfaces*/',
        [
          for (final surface in surfaces)
            '(${surface.width}.0, ${surface.height}.0, ${surface.textScale})',
        ].join(', '),
      )
      .replaceFirst(
        '/*fonts*/',
        [
          for (final MapEntry(key: family, value: assets)
              in projectFonts.entries)
            '(${_dartString(family)}, [${assets.map(_dartString).join(', ')}])',
        ].join(', '),
      )
      .replaceFirst(
        '/*guidelines*/',
        [for (final guideline in guidelines) guideline.symbol].join(', '),
      )
      .replaceFirst(
        '/*mains*/',
        [for (final (:alias, file: _) in aliases) '$alias.main();'].join(' '),
      );
}

String _dartString(String value) =>
    "'${value.replaceAll(r'\', r'\\').replaceAll("'", r"\'").replaceAll(r'$', r'\$')}'";

const _template = r'''
// Generated by Ritual's UI sweep (G8) for one run, then deleted. Never commit it.
// ignore_for_file: type=lint
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/*imports*/

const _surfaces = <(double, double, double)>[/*surfaces*/];
const _projectFonts = <(String, List<String>)>[/*fonts*/];
const _guidelines = <AccessibilityGuideline>[/*guidelines*/];

/// The guidelines only read the binding.
class _Tester implements WidgetTester {
  _Tester(this.binding);
  @override
  final TestWidgetsFlutterBinding binding;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Checks the guidelines after each widget test's body, while its tree is still mounted.
class _SweepBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  Future<void> runTest(
    Future<void> Function() testBody,
    VoidCallback invariantTester, {
    String description = '',
  }) => super.runTest(() async {
    final handle = ensureSemantics();
    try {
      await testBody();
      final problems = <String>[];
      for (final guideline in _guidelines) {
        final result = await guideline.evaluate(_Tester(this));
        if (!result.passed) problems.add('${guideline.description}: ${result.reason}');
      }
      if (problems.isNotEmpty) fail('accessibility: ${problems.join('\n')}');
    } finally {
      handle.dispose();
    }
  }, invariantTester, description: description);
}

/// Layout check, not pixel check: project goldens pass in the sweep.
class _AnyGolden extends GoldenFileComparator {
  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async => true;
  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {}
}

/// Real fonts: the Ahem test font over-reports overflow (spike S1).
Future<void> _loadFonts() async {
  final families = <String, FontLoader>{};
  void add(String family, File file) => (families[family] ??= FontLoader(family))
      .addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  final root = Platform.environment['FLUTTER_ROOT'];
  final material = Directory('$root/bin/cache/artifacts/material_fonts');
  if (root != null && material.existsSync()) {
    for (final file in material.listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (!name.endsWith('.ttf') && !name.endsWith('.otf')) continue;
      if (name.startsWith('Roboto')) add('Roboto', file);
      if (name.startsWith('MaterialIcons')) add('MaterialIcons', file);
    }
  }
  for (final (family, assets) in _projectFonts) {
    for (final asset in assets) {
      if (File(asset).existsSync()) add(family, File(asset));
    }
  }
  for (final loader in families.values) {
    await loader.load();
  }
}

void main() {
  final binding = _SweepBinding();
  setUpAll(() async {
    goldenFileComparator = _AnyGolden();
    await _loadFonts();
  });
  for (final (width, height, scale) in _surfaces) {
    group('[sweep ${width.toInt()}x${height.toInt()}@$scale]', () {
      setUp(() {
        binding.platformDispatcher.views.first
          ..devicePixelRatio = 1
          ..physicalSize = Size(width, height);
        binding.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(() {
          binding.platformDispatcher.views.first
            ..resetDevicePixelRatio()
            ..resetPhysicalSize();
          binding.platformDispatcher.clearTextScaleFactorTestValue();
        });
      });
      /*mains*/
    });
  }
}
''';
