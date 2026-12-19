import 'dart:io';

import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/detect/traits.dart';
import 'package:yaml/yaml.dart';

export 'traits.dart' show AppPlatform, ProjectTrait;

enum ProjectKind {
  flutterApp('flutter_app'),
  flutterPackage('flutter_package'),
  dartServer('dart_server'),
  dartWeb('dart_web'),
  dartCli('dart_cli'),
  dartPackage('dart_package');

  const ProjectKind(this.id);
  final String id;
}

/// What a detected framework is for; [Enum.name] is the JSON key.
enum FrameworkCategory { state, routing, models, di, server, web, design }

/// Frameworks Ritual recognizes, each with the direct dependencies that signal it.
/// Declaration order is precedence within a category: the first match wins, so
/// `serverpod` beats `dartFrog` beats `shelf` (both depend on shelf anyway).
enum Framework {
  riverpod(FrameworkCategory.state, [
    'flutter_riverpod',
    'hooks_riverpod',
    'riverpod',
  ]),
  bloc(FrameworkCategory.state, ['flutter_bloc', 'bloc']),
  provider(FrameworkCategory.state, ['provider']),
  getx(FrameworkCategory.state, ['get']),
  mobx(FrameworkCategory.state, ['mobx', 'flutter_mobx']),
  signals(FrameworkCategory.state, [
    'signals',
    'signals_flutter',
    'signals_core',
  ]),
  redux(FrameworkCategory.state, ['redux', 'flutter_redux', 'async_redux']),
  stacked(FrameworkCategory.state, ['stacked']),
  goRouter(FrameworkCategory.routing, ['go_router'], id: 'go_router'),
  autoRoute(FrameworkCategory.routing, ['auto_route'], id: 'auto_route'),
  beamer(FrameworkCategory.routing, ['beamer']),
  freezed(FrameworkCategory.models, ['freezed_annotation']),
  jsonSerializable(FrameworkCategory.models, [
    'json_annotation',
  ], id: 'json_serializable'),
  builtValue(FrameworkCategory.models, ['built_value'], id: 'built_value'),
  dartMappable(FrameworkCategory.models, [
    'dart_mappable',
  ], id: 'dart_mappable'),
  getIt(FrameworkCategory.di, ['get_it'], id: 'get_it'),
  injectable(FrameworkCategory.di, ['injectable']),
  serverpod(FrameworkCategory.server, ['serverpod']),
  dartFrog(FrameworkCategory.server, ['dart_frog'], id: 'dart_frog'),
  shelf(FrameworkCategory.server, ['shelf']),
  jaspr(FrameworkCategory.web, ['jaspr']),
  mix(FrameworkCategory.design, ['mix']),
  forui(FrameworkCategory.design, ['forui']),
  // shad is shadcn_ui's successor (now maintained by Serverpod); shadcn_flutter is unrelated.
  shad(FrameworkCategory.design, ['shad', 'shadcn_ui']),
  shadcnFlutter(FrameworkCategory.design, [
    'shadcn_flutter',
  ], id: 'shadcn_flutter'),
  moonDesign(FrameworkCategory.design, ['moon_design'], id: 'moon_design'),
  fluentUi(FrameworkCategory.design, ['fluent_ui'], id: 'fluent_ui'),
  macosUi(FrameworkCategory.design, ['macos_ui'], id: 'macos_ui');

  const Framework(this.category, this.packages, {String? id}) : _id = id;

  final FrameworkCategory category;

  /// Direct dependencies whose presence means the project uses this framework.
  final List<String> packages;
  final String? _id;

  /// Stable snake_case identifier used in JSON and ritual.yaml.
  String get id => _id ?? name;
}

/// build_runner builders Ritual recognizes; codegen needs build_runner plus one of these.
enum CodegenBuilder {
  autoRouteGenerator('auto_route_generator'),
  builtValueGenerator('built_value_generator'),
  dartMappableBuilder('dart_mappable_builder'),
  driftDev('drift_dev'),
  freezed('freezed'),
  goRouterBuilder('go_router_builder'),
  injectableGenerator('injectable_generator'),
  jasprBuilder('jaspr_builder'),
  jsonSerializable('json_serializable'),
  mockito('mockito'),
  retrofitGenerator('retrofit_generator'),
  riverpodGenerator('riverpod_generator');

  const CodegenBuilder(this.package);

  /// The pub package that provides the builder.
  final String package;
}

/// SDK constraints from one source: pubspec `environment:` or pubspec.lock `sdks:`.
typedef SdkConstraints = ({String? dart, String? flutter});

typedef TestSetup = ({
  bool present,
  bool goldens,
  bool flutterTestConfig,
  bool integrationTest,
});

/// What Ritual knows about a project from its own files alone: no analysis, no network,
/// nothing from the machine (toolchain facts such as an FVM pin live in [Toolchain]).
class ProjectProfile {
  ProjectProfile({
    required this.name,
    required this.kind,
    required this.environment,
    required this.lockSdks,
    required this.packages,
    required this.frameworks,
    required this.builders,
    required this.hasBuildYaml,
    required this.tests,
    required this.lints,
    required this.workspace,
    required this.localPackages,
    required this.platforms,
    required this.traits,
  });

  final String name;
  final ProjectKind kind;

  /// SDK constraints the project declares in pubspec `environment:`.
  final SdkConstraints environment;

  /// SDK constraints from pubspec.lock `sdks:` (what the resolved packages require).
  final SdkConstraints lockSdks;

  /// Direct dependencies → resolved version from pubspec.lock (null when not locked).
  final Map<String, String?> packages;
  final Map<FrameworkCategory, Framework> frameworks;
  final List<CodegenBuilder> builders;
  final bool hasBuildYaml;
  final TestSetup tests;
  final List<String> lints;
  final List<String> workspace;

  /// Packages that live inside the project (path dependencies and workspace members): pub
  /// name → project-relative folder. The index treats their code as project code.
  final Map<String, String> localPackages;

  /// Platform folders present (Flutter projects; empty when none are checked in).
  final List<AppPlatform> platforms;
  final List<ProjectTrait> traits;

  bool get usesFlutter =>
      kind == ProjectKind.flutterApp || kind == ProjectKind.flutterPackage;

  bool get usesDartFrog =>
      frameworks[FrameworkCategory.server] == Framework.dartFrog;

  bool get usesJaspr => frameworks[FrameworkCategory.web] == Framework.jaspr;

  bool get usesServerpod =>
      frameworks[FrameworkCategory.server] == Framework.serverpod;

  bool get usesCodegen =>
      packages.containsKey('build_runner') && builders.isNotEmpty;

  Map<String, Object?> toJson() => {
    'name': name,
    'kind': kind.id,
    'sdk': {
      'dart': environment.dart,
      'flutter': environment.flutter,
      'lock': {'dart': lockSdks.dart, 'flutter': lockSdks.flutter},
    },
    'frameworks': {
      for (final MapEntry(:key, :value) in frameworks.entries)
        key.name: value.id,
    },
    'codegen': {
      'enabled': usesCodegen,
      'builders': [for (final builder in builders) builder.package],
      'build_yaml': hasBuildYaml,
    },
    'tests': {
      'present': tests.present,
      'goldens': tests.goldens,
      'flutter_test_config': tests.flutterTestConfig,
      'integration_test': tests.integrationTest,
    },
    'lints': lints,
    'workspace': workspace,
    'local_packages': localPackages,
    'platforms': [for (final platform in platforms) platform.name],
    'traits': [for (final trait in traits) trait.id],
    'packages': packages,
  };
}

/// Builds a [ProjectProfile] for the pub package (or workspace/Melos root) at [root].
/// Throws [FileSystemException] if there is no pubspec.yaml.
ProjectProfile detect(Directory root) {
  final pubspec =
      _readYaml(root, 'pubspec.yaml') ??
      (throw FileSystemException('No pubspec.yaml', root.path));
  final lock = _readYaml(root, 'pubspec.lock');
  final workspace = _workspaceMembers(root, pubspec);
  final localPackages = _localPackages(root, pubspec, workspace);
  final aggregated = _aggregateDeps(root, pubspec, lock, workspace);
  final packages = aggregated.packages;
  final frameworks = _frameworks(aggregated.runtimeDeps);
  final usesFlutter = aggregated.usesFlutter;
  final kind = _kind(root, pubspec, frameworks, usesFlutter: usesFlutter);
  final environment = _sdkConstraints(pubspec['environment'], dartKey: 'sdk');
  return ProjectProfile(
    name: pubspec['name'] as String,
    kind: kind,
    environment: environment,
    lockSdks: _sdkConstraints(lock?['sdks'], dartKey: 'dart'),
    packages: packages,
    frameworks: frameworks,
    builders: [
      for (final builder in CodegenBuilder.values)
        if (packages.containsKey(builder.package)) builder,
    ],
    hasBuildYaml: File('${root.path}/build.yaml').existsSync(),
    tests: _testSetup(root),
    lints: _lintIncludes(root),
    workspace: workspace,
    localPackages: localPackages,
    platforms: usesFlutter ? detectPlatforms(root) : const [],
    traits: detectTraits((
      root: root,
      packages: packages,
      isPackage:
          kind == ProjectKind.dartPackage || kind == ProjectKind.flutterPackage,
      dartSdk: environment.dart,
      flutterModule: _mapOf(pubspec['flutter']).containsKey('module'),
      publishable:
          pubspec['publish_to'] != 'none' && pubspec['version'] != null,
    )),
  );
}

typedef _AggregatedDeps = ({
  Map<String, String?> packages,
  Set<String> runtimeDeps,
  bool usesFlutter,
});

_AggregatedDeps _aggregateDeps(
  Directory root,
  Map<Object?, Object?> pubspec,
  Map<Object?, Object?>? lock,
  List<String> workspace,
) {
  final packages = {..._directPackages(pubspec, lock)};
  final runtimeDeps = _mapOf(
    pubspec['dependencies'],
  ).keys.cast<String>().toSet();
  var usesFlutter = _isSdkDep(_mapOf(pubspec['dependencies'])['flutter']);
  for (final member in workspace) {
    final dir = Directory(pathlib.join(root.path, member));
    final memberSpec = _readYaml(dir, 'pubspec.yaml');
    if (memberSpec == null) continue;
    final memberLock = _readYaml(dir, 'pubspec.lock') ?? lock;
    for (final entry in _directPackages(memberSpec, memberLock).entries) {
      packages.putIfAbsent(entry.key, () => entry.value);
    }
    final memberDeps = _mapOf(memberSpec['dependencies']);
    runtimeDeps.addAll(memberDeps.keys.cast<String>());
    if (_isSdkDep(memberDeps['flutter'])) usesFlutter = true;
  }
  final sorted = Map.fromEntries(
    packages.entries.toList()
      ..sort((left, right) => left.key.compareTo(right.key)),
  );
  return (packages: sorted, runtimeDeps: runtimeDeps, usesFlutter: usesFlutter);
}

/// Workspace members declared via Dart `workspace:` or `melos.yaml` `packages:`.
List<String> _workspaceMembers(Directory root, Map<Object?, Object?> pubspec) {
  final pubWorkspace = _listOf(
    pubspec['workspace'],
  ).whereType<String>().toList();
  if (pubWorkspace.isNotEmpty) return pubWorkspace;
  final melos = _readYaml(root, 'melos.yaml');
  if (melos == null) return const [];
  final patterns = [
    for (final pattern in _listOf(melos['packages']).whereType<String>())
      if (!pattern.startsWith('!')) Glob(pattern),
  ];
  if (patterns.isEmpty) return const [];
  return _discoverMelosPackages(root, patterns);
}

List<String> _discoverMelosPackages(Directory root, List<Glob> patterns) {
  final members = <String>[];
  void walk(Directory dir, String prefix) {
    for (final entity in dir.listSync()) {
      if (entity is! Directory) continue;
      final name = pathlib.basename(entity.path);
      if (name.startsWith('.') || name == 'build') continue;
      final relative = prefix.isEmpty ? name : '$prefix/$name';
      if (File(pathlib.join(entity.path, 'pubspec.yaml')).existsSync()) {
        if (patterns.any((glob) => glob.matches(relative))) {
          members.add(relative);
        }
        continue;
      }
      walk(entity, relative);
    }
  }

  walk(root, '');
  return members..sort();
}

/// Path dependencies and workspace members that resolve to a folder inside [root].
Map<String, String> _localPackages(
  Directory root,
  Map<Object?, Object?> pubspec,
  List<String> workspace,
) {
  final folders = {
    for (final spec in {
      ..._mapOf(pubspec['dependencies']),
      ..._mapOf(pubspec['dev_dependencies']),
    }.values)
      if (spec case {'path': final String path}) path,
    ...workspace,
  };
  final local = <String, String>{};
  for (final folder in folders) {
    final relative = pathlib.posix.normalize(folder);
    if (relative.startsWith('..') || pathlib.isAbsolute(relative)) continue;
    final name = _readYaml(
      Directory(pathlib.join(root.path, relative)),
      'pubspec.yaml',
    )?['name'];
    if (name is String) local[name] = relative;
  }
  return Map.fromEntries(
    local.entries.toList()
      ..sort((left, right) => left.key.compareTo(right.key)),
  );
}

// SDK deps (`flutter: {sdk: flutter}`) aren't pub packages.
bool _isSdkDep(Object? spec) => spec is Map && spec.containsKey('sdk');

Map<String, String?> _directPackages(
  Map<Object?, Object?> pubspec,
  Map<Object?, Object?>? lock,
) {
  final locked = _mapOf(lock?['packages']);
  final direct = {
    ..._mapOf(pubspec['dependencies']),
    ..._mapOf(pubspec['dev_dependencies']),
  }..removeWhere((_, spec) => _isSdkDep(spec));
  final names = direct.keys.cast<String>().toList()..sort();
  return {
    for (final name in names) name: _mapOf(locked[name])['version'] as String?,
  };
}

Map<FrameworkCategory, Framework> _frameworks(Set<String> runtimeDeps) {
  final found = <FrameworkCategory, Framework>{};
  for (final framework in Framework.values) {
    if (framework.packages.any(runtimeDeps.contains)) {
      found.putIfAbsent(framework.category, () => framework);
    }
  }
  return found;
}

SdkConstraints _sdkConstraints(Object? section, {required String dartKey}) {
  final constraints = _mapOf(section);
  return (
    dart: constraints[dartKey] as String?,
    flutter: constraints['flutter'] as String?,
  );
}

ProjectKind _kind(
  Directory root,
  Map<Object?, Object?> pubspec,
  Map<FrameworkCategory, Framework> frameworks, {
  required bool usesFlutter,
}) {
  if (usesFlutter) {
    return _hasFlutterEntrypoint(root)
        ? ProjectKind.flutterApp
        : ProjectKind.flutterPackage;
  }
  if (frameworks.containsKey(FrameworkCategory.server)) {
    return ProjectKind.dartServer;
  }
  if (frameworks.containsKey(FrameworkCategory.web)) return ProjectKind.dartWeb;
  final bin = Directory('${root.path}/bin');
  final hasBinScript =
      bin.existsSync() &&
      bin.listSync().any((entity) => entity.path.endsWith('.dart'));
  return pubspec['executables'] != null || hasBinScript
      ? ProjectKind.dartCli
      : ProjectKind.dartPackage;
}

bool _hasFlutterEntrypoint(Directory root) {
  final lib = Directory('${root.path}/lib');
  if (lib.existsSync()) {
    for (final entity in lib.listSync().whereType<File>()) {
      final name = pathlib.basename(entity.path);
      if (name == 'main.dart' ||
          (name.startsWith('main_') && name.endsWith('.dart'))) {
        return true;
      }
    }
  }
  return false;
}

TestSetup _testSetup(Directory root) {
  final testDir = Directory('${root.path}/test');
  final files = testDir.existsSync()
      ? testDir
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList()
      : <File>[];
  return (
    present: files.isNotEmpty,
    goldens: files.any(
      (file) => file.readAsStringSync().contains('matchesGoldenFile('),
    ),
    flutterTestConfig: files.any(
      (file) => file.uri.pathSegments.last == 'flutter_test_config.dart',
    ),
    integrationTest: Directory('${root.path}/integration_test').existsSync(),
  );
}

List<String> _lintIncludes(Directory root) =>
    switch (_readYaml(root, 'analysis_options.yaml')?['include']) {
      final String single => [single],
      final List<Object?> several => several.cast<String>(),
      _ => const [],
    };

Map<Object?, Object?>? _readYaml(Directory root, String fileName) {
  final file = File('${root.path}/$fileName');
  if (!file.existsSync()) return null;
  try {
    final doc = loadYaml(file.readAsStringSync());
    return doc is Map<Object?, Object?> ? doc : null;
  } on YamlException {
    return null;
  } on FileSystemException {
    return null;
  }
}

Map<Object?, Object?> _mapOf(Object? value) =>
    value is Map<Object?, Object?> ? value : const {};

List<Object?> _listOf(Object? value) =>
    value is List<Object?> ? value : const [];

/// The packages one task may change, relative to [root]: the project itself, its workspace/Melos
/// members (if any), and for a Serverpod server its generated client and Flutter app next to it.
List<String> taskPackages(Directory root) {
  if (!File('${root.path}/pubspec.yaml').existsSync()) return const ['.'];
  final profile = detect(root);
  if (profile.workspace.isNotEmpty) {
    final hasRootCode =
        Directory('${root.path}/lib').existsSync() ||
        Directory('${root.path}/test').existsSync();
    return [if (hasRootCode) '.', ...profile.workspace];
  }
  final stem = profile.name.replaceFirst(RegExp(r'_server$'), '');
  return [
    '.',
    if (profile.usesServerpod)
      for (final suffix in ['client', 'flutter'])
        if (File('${root.path}/../${stem}_$suffix/pubspec.yaml').existsSync())
          '../${stem}_$suffix',
  ];
}
