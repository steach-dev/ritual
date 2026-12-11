/// Axis used for grouping and `ritual init` disambiguation.
enum ArchetypeAxis { runtime, state, platform, maintenance, tooling, workspace }

/// Concrete actions Ritual turns on in `init`, `doctor`, or code generation.
enum RitualEffect {
  // P2: Dart Package & CLI
  pubScoreAndExportsChecks,
  cliEntrypointTemplates,
  forbidFlutterImportsCheck,

  // P3: Dart Backends
  shelfHandlerTemplates,
  dartFrogRouteTemplates,
  serverpodProtocolChecks,
  serverSecurityAndDockerChecks,

  // P5: Jaspr Web
  jasprComponentTemplates,
  jasprSsrHydrationChecks,

  // Legacy Maintenance
  doctorLegacyUpgradePath,
  disableDart3SyntaxSuggestions,
  forbidNullSafetyAssumptions,

  // Flutter State & Architecture
  riverpodProviderTemplates,
  blocEventStateTemplates,
  providerChangeNotifierTemplates,
  flutterOfficialMvvmTemplates,
  signalsReactiveTemplates,
  getxControllerTemplates,
  mobxStoreTemplates,
  reduxActionReducerTemplates,
  stackedViewModelTemplates,

  // Platform, Tooling & Workspace
  buildRunnerWatchCheck,
  addToAppEngineGroupChecks,
  embeddedFfiAndMemoryChecks,
  melosWorkspaceChecks,
  flameGameLoopTemplates,
}

/// Version ceiling for detecting legacy SDK constraints.
enum SdkCeiling {
  /// SDK lower bound < 2.12.0 (pre-null-safety).
  preNullSafety,

  /// SDK lower bound >= 2.12.0 and < 3.0.0 (pre-Dart 3).
  preDart3,
}

/// Typed workspace archetypes with purely declarative matchers, typed effects,
/// and the specific failure mode each archetype prevents.
enum WorkspaceArchetype {
  // ---------------------------------------------------------------------------
  // P2: Dart Package & CLI Authors
  // ---------------------------------------------------------------------------
  dartPackage(
    axis: ArchetypeAxis.runtime,
    anyFiles: {'pubspec.yaml'},
    dirs: {'lib'},
    minDirMatches: 1,
    excludesPackages: {'flutter', 'jaspr', 'shelf', 'dart_frog', 'serverpod'},
    effects: {
      RitualEffect.pubScoreAndExportsChecks,
      RitualEffect.forbidFlutterImportsCheck,
    },
    prevents:
        'Leaking Flutter SDK imports into pure Dart packages or failing pub.dev pana scoring.',
  ),
  dartCli(
    axis: ArchetypeAxis.runtime,
    anyPackages: {'args', 'cli_completion', 'mason_logger'},
    anyPubspecKeys: {'executables'},
    dirs: {'bin'},
    minDirMatches: 1,
    excludesPackages: {'flutter', 'jaspr', 'shelf', 'dart_frog', 'serverpod'},
    effects: {
      RitualEffect.cliEntrypointTemplates,
      RitualEffect.forbidFlutterImportsCheck,
    },
    prevents:
        'Scaffolding widget/UI boilerplate in a CLI tool or missing executable entrypoints.',
  ),

  // ---------------------------------------------------------------------------
  // P3: Dart Backends (Shelf / Dart Frog / Serverpod)
  // ---------------------------------------------------------------------------
  shelfBackend(
    axis: ArchetypeAxis.runtime,
    anyPackages: {'shelf', 'shelf_router'},
    excludesPackages: {'dart_frog', 'jaspr'},
    effects: {
      RitualEffect.shelfHandlerTemplates,
      RitualEffect.serverSecurityAndDockerChecks,
      RitualEffect.forbidFlutterImportsCheck,
    },
    prevents:
        'Client-side assumptions (BuildContext, widget tests) leaking into Shelf middleware and handlers.',
  ),
  dartFrogBackend(
    axis: ArchetypeAxis.runtime,
    requiredPackages: {'dart_frog'},
    effects: {
      RitualEffect.dartFrogRouteTemplates,
      RitualEffect.serverSecurityAndDockerChecks,
      RitualEffect.forbidFlutterImportsCheck,
    },
    prevents:
        'Breaking file-based route conventions or middleware scoping in Dart Frog.',
  ),
  serverpodBackend(
    axis: ArchetypeAxis.runtime,
    requiredPackages: {'serverpod'},
    effects: {
      RitualEffect.serverpodProtocolChecks,
      RitualEffect.serverSecurityAndDockerChecks,
      RitualEffect.forbidFlutterImportsCheck,
    },
    prevents:
        'Hand-editing generated Serverpod protocol files or desyncing client/server schemas.',
  ),

  // ---------------------------------------------------------------------------
  // P5: Jaspr Web (SSR / Static / Client)
  // ---------------------------------------------------------------------------
  jasprWeb(
    axis: ArchetypeAxis.runtime,
    anyPackages: {'jaspr'},
    anyFiles: {
      'lib/jaspr_options.dart',
      'lib/main.server.dart',
      'lib/main.client.dart',
    },
    anyPubspecKeys: {'jaspr'},
    effects: {
      RitualEffect.jasprComponentTemplates,
      RitualEffect.jasprSsrHydrationChecks,
    },
    prevents:
        'Applying Flutter canvas/Material widget patterns to DOM-based Jaspr components or breaking @client hydration.',
  ),

  // ---------------------------------------------------------------------------
  // Legacy Maintenance
  // ---------------------------------------------------------------------------
  legacyPreNullSafety(
    axis: ArchetypeAxis.maintenance,
    sdkCeiling: SdkCeiling.preNullSafety,
    effects: {
      RitualEffect.doctorLegacyUpgradePath,
      RitualEffect.forbidNullSafetyAssumptions,
      RitualEffect.disableDart3SyntaxSuggestions,
    },
    prevents:
        'Generating null-safe or Dart 3 code that fails to compile on pre-2.12 legacy repositories.',
  ),
  legacyPreDart3(
    axis: ArchetypeAxis.maintenance,
    sdkCeiling: SdkCeiling.preDart3,
    effects: {
      RitualEffect.doctorLegacyUpgradePath,
      RitualEffect.disableDart3SyntaxSuggestions,
    },
    prevents:
        'Suggesting sealed classes, records, or pattern matching on repositories locked to Dart 2.x.',
  ),

  // ---------------------------------------------------------------------------
  // Flutter State & Architecture (Co-existable; >1 triggers 1 init question)
  // ---------------------------------------------------------------------------
  riverpodState(
    axis: ArchetypeAxis.state,
    anyPackages: {'flutter_riverpod', 'hooks_riverpod', 'riverpod'},
    effects: {RitualEffect.riverpodProviderTemplates},
    prevents:
        'Reading providers outside ProviderScope or mixing incompatible Riverpod APIs.',
  ),
  blocState(
    axis: ArchetypeAxis.state,
    anyPackages: {'flutter_bloc', 'bloc'},
    effects: {RitualEffect.blocEventStateTemplates},
    prevents:
        'Mutating Bloc state in place or calling context.read inside build() instead of BlocBuilder.',
  ),
  providerState(
    axis: ArchetypeAxis.state,
    anyPackages: {'provider'},
    effects: {RitualEffect.providerChangeNotifierTemplates},
    prevents:
        'Creating ChangeNotifiers inside build() or triggering ProviderNotFoundException across routes.',
  ),
  flutterOfficialMvvm(
    axis: ArchetypeAxis.state,
    requiredPackages: {'flutter'},
    dirs: {'lib/ui', 'lib/data/repositories', 'lib/data/services'},
    minDirMatches: 2,
    excludesPackages: {
      'flutter_riverpod',
      'hooks_riverpod',
      'riverpod',
      'flutter_bloc',
      'bloc',
      'provider',
      'signals_flutter',
      'signals',
      'get',
      'mobx',
      'flutter_mobx',
      'redux',
      'flutter_redux',
      'async_redux',
      'stacked',
    },
    effects: {RitualEffect.flutterOfficialMvvmTemplates},
    prevents:
        'Introducing third-party state libraries into teams standardized on Flutter SDK ChangeNotifier/Command MVVM.',
  ),
  signalsState(
    axis: ArchetypeAxis.state,
    anyPackages: {'signals_flutter', 'signals', 'signals_core'},
    effects: {RitualEffect.signalsReactiveTemplates},
    prevents:
        'Wrapping entire subtrees in Watch() instead of surgical signal reads.',
  ),
  getxState(
    axis: ArchetypeAxis.state,
    anyPackages: {'get'},
    effects: {RitualEffect.getxControllerTemplates},
    prevents:
        'Leaking GetxController instances or mixing GetX navigation with conflicting Navigator 2.0 routers.',
  ),
  mobxState(
    axis: ArchetypeAxis.state,
    anyPackages: {'mobx', 'flutter_mobx'},
    effects: {RitualEffect.mobxStoreTemplates},
    prevents: 'Untracked observable mutations outside @action methods.',
  ),
  reduxState(
    axis: ArchetypeAxis.state,
    anyPackages: {'redux', 'flutter_redux', 'async_redux'},
    effects: {RitualEffect.reduxActionReducerTemplates},
    prevents:
        'Mutating store state outside pure reducers or bypassing middleware for side effects.',
  ),
  stackedArchitecture(
    axis: ArchetypeAxis.state,
    anyPackages: {'stacked', 'stacked_services'},
    effects: {RitualEffect.stackedViewModelTemplates},
    prevents:
        'Breaking locator registration order or bypassing Stacked ViewModel lifecycles.',
  ),

  // ---------------------------------------------------------------------------
  // Platform, Tooling & Workspace Topology
  // ---------------------------------------------------------------------------
  flutterAddToApp(
    axis: ArchetypeAxis.platform,
    requiredPackages: {'flutter'},
    anyDirs: {'.android', '.ios'},
    anyPubspecKeys: {'flutter.module'},
    effects: {RitualEffect.addToAppEngineGroupChecks},
    prevents:
        'Assuming a standalone Flutter entrypoint and breaking host native AAR/XCFramework builds.',
  ),
  flutterEmbedded(
    axis: ArchetypeAxis.platform,
    requiredPackages: {'flutter'},
    anyFiles: {'flutter-pi.conf'},
    anyDirs: {'elinux'},
    effects: {RitualEffect.embeddedFfiAndMemoryChecks},
    prevents:
        'Adding mobile-only plugins (iOS/Android channels) to headless or eLinux/flutter-pi targets.',
  ),
  flameGame(
    axis: ArchetypeAxis.platform,
    requiredPackages: {'flame'},
    effects: {RitualEffect.flameGameLoopTemplates},
    prevents:
        'Running game-loop physics or per-frame state updates through standard Flutter setState().',
  ),
  buildRunnerCodegen(
    axis: ArchetypeAxis.tooling,
    requiredPackages: {'build_runner'},
    effects: {RitualEffect.buildRunnerWatchCheck},
    prevents:
        'Committing stale .g.dart / .freezed.dart files after editing annotated models or stores.',
  ),
  melosMonorepo(
    axis: ArchetypeAxis.workspace,
    anyPackages: {'melos'},
    anyFiles: {'melos.yaml'},
    anyPubspecKeys: {'melos', 'workspace'},
    effects: {RitualEffect.melosWorkspaceChecks},
    prevents:
        'Running single-package pub/test commands that miss workspace-linked local packages.',
  );

  const WorkspaceArchetype({
    required this.axis,
    this.requiredPackages = const {},
    this.excludesPackages = const {},
    this.anyPackages = const {},
    this.anyFiles = const {},
    this.anyDirs = const {},
    this.anyPubspecKeys = const {},
    this.dirs = const {},
    this.minDirMatches = 0,
    this.sdkCeiling,
    required this.effects,
    required this.prevents,
  });

  final ArchetypeAxis axis;

  /// ALL of these packages must be present (AND).
  final Set<String> requiredPackages;

  /// NONE of these packages may be present (NOT).
  final Set<String> excludesPackages;

  /// At least ONE of these positive signals (anyPackages / anyFiles / anyDirs /
  /// anyPubspecKeys) must match when any of those sets is non-empty (OR).
  final Set<String> anyPackages;
  final Set<String> anyFiles;
  final Set<String> anyDirs;
  final Set<String> anyPubspecKeys;

  /// Structural directory threshold (requires at least `minDirMatches` hits).
  final Set<String> dirs;
  final int minDirMatches;

  final SdkCeiling? sdkCeiling;
  final Set<RitualEffect> effects;
  final String prevents;
}

/// Immutable snapshot of a repository parsed by Ritual's IO layer.
final class WorkspaceSnapshot {
  const WorkspaceSnapshot({
    required this.dependencies,
    required this.devDependencies,
    required this.pubspecKeys,
    required this.existingFiles,
    required this.existingDirs,
    this.sdkLowerBound,
  });

  final Set<String> dependencies;
  final Set<String> devDependencies;
  final Set<String> pubspecKeys;
  final Set<String> existingFiles;
  final Set<String> existingDirs;

  /// Parsed minimum Dart SDK version from `environment.sdk` (e.g. (2, 11, 0)).
  final ({int major, int minor, int patch})? sdkLowerBound;

  Set<String> get allPackages => {...dependencies, ...devDependencies};
}

/// Single question `ritual init` asks when multiple archetypes on an
/// exclusive-scaffold axis coexist in one repo.
final class InitDisambiguationQuestion {
  const InitDisambiguationQuestion({
    required this.axis,
    required this.prompt,
    required this.candidates,
  });

  final ArchetypeAxis axis;
  final String prompt;
  final List<WorkspaceArchetype> candidates;
}

/// Non-blocking soft prior surfaced by `ritual doctor` (never a hard error).
final class SoftPriorAdvisory {
  const SoftPriorAdvisory({required this.archetypes, required this.message});

  final Set<WorkspaceArchetype> archetypes;
  final String message;
}

final class DetectionResult {
  const DetectionResult({
    required this.matched,
    required this.ambiguities,
    required this.advisories,
    required this.activeEffects,
  });

  final Set<WorkspaceArchetype> matched;
  final List<InitDisambiguationQuestion> ambiguities;
  final List<SoftPriorAdvisory> advisories;
  final Set<RitualEffect> activeEffects;

  bool get hasUnresolvedAmbiguities => ambiguities.isNotEmpty;
}

final class ArchetypeDetector {
  const ArchetypeDetector();

  DetectionResult detect(
    WorkspaceSnapshot snapshot, {
    Map<ArchetypeAxis, WorkspaceArchetype> userChoices = const {},
  }) {
    final matched = <WorkspaceArchetype>{
      for (final archetype in WorkspaceArchetype.values)
        if (_matches(archetype, snapshot)) archetype,
    };

    // 1. Disambiguation: if >1 state archetype is present and unresolved,
    //    emit a single question and hold back conflicting state effects.
    final ambiguities = <InitDisambiguationQuestion>[];
    final unresolvedAxes = <ArchetypeAxis>{};
    final stateMatches = matched
        .where((a) => a.axis == ArchetypeAxis.state)
        .toList();

    if (stateMatches.length > 1 &&
        !userChoices.containsKey(ArchetypeAxis.state)) {
      unresolvedAxes.add(ArchetypeAxis.state);
      ambiguities.add(
        InitDisambiguationQuestion(
          axis: ArchetypeAxis.state,
          prompt:
              'Multiple state libraries detected (${stateMatches.map((a) => a.name).join(', ')}). '
              'Which should Ritual scaffold for new features?',
          candidates: stateMatches,
        ),
      );
    }

    // 2. Soft priors: advisories only, never hard incompatibilities.
    final advisories = _evaluateSoftPriors(matched);

    // 3. Compute active effects (skipping unresolved ambiguous axes and
    //    non-selected candidates on resolved axes).
    final activeEffects = <RitualEffect>{};
    for (final archetype in matched) {
      if (unresolvedAxes.contains(archetype.axis)) continue;
      if (userChoices.containsKey(archetype.axis) &&
          userChoices[archetype.axis] != archetype) {
        continue;
      }
      activeEffects.addAll(archetype.effects);
    }

    return DetectionResult(
      matched: matched,
      ambiguities: ambiguities,
      advisories: advisories,
      activeEffects: activeEffects,
    );
  }

  bool _matches(WorkspaceArchetype a, WorkspaceSnapshot s) {
    final pkgs = s.allPackages;

    // 1. Exclusions (NOT)
    if (a.excludesPackages.any(pkgs.contains)) return false;

    // 2. Required packages (AND)
    if (!a.requiredPackages.every(pkgs.contains)) return false;

    // 3. SDK ceiling (AND)
    if (a.sdkCeiling != null &&
        !_matchesSdkCeiling(a.sdkCeiling!, s.sdkLowerBound)) {
      return false;
    }

    // 4. Structural directory threshold (AND)
    if (a.minDirMatches > 0) {
      final dirHits = a.dirs.where(s.existingDirs.contains).length;
      if (dirHits < a.minDirMatches) return false;
    }

    // 5. Positive OR signals (if any OR set is defined, at least one must hit)
    final hasOrSignals =
        a.anyPackages.isNotEmpty ||
        a.anyFiles.isNotEmpty ||
        a.anyDirs.isNotEmpty ||
        a.anyPubspecKeys.isNotEmpty;

    if (hasOrSignals) {
      final anyHit =
          a.anyPackages.any(pkgs.contains) ||
          a.anyFiles.any(s.existingFiles.contains) ||
          a.anyDirs.any(s.existingDirs.contains) ||
          a.anyPubspecKeys.any(s.pubspecKeys.contains);
      if (!anyHit) return false;
    }

    return true;
  }

  bool _matchesSdkCeiling(
    SdkCeiling ceiling,
    ({int major, int minor, int patch})? v,
  ) {
    if (v == null) return false;
    return switch (ceiling) {
      SdkCeiling.preNullSafety => v.major < 2 || (v.major == 2 && v.minor < 12),
      SdkCeiling.preDart3 => v.major == 2 && v.minor >= 12,
    };
  }

  List<SoftPriorAdvisory> _evaluateSoftPriors(Set<WorkspaceArchetype> matched) {
    final advisories = <SoftPriorAdvisory>[];

    if (matched.contains(WorkspaceArchetype.getxState) &&
        matched.contains(WorkspaceArchetype.melosMonorepo)) {
      advisories.add(
        const SoftPriorAdvisory(
          archetypes: {
            WorkspaceArchetype.getxState,
            WorkspaceArchetype.melosMonorepo,
          },
          message:
              'GetX global service locator detected inside a Melos monorepo; '
              'ensure cross-package controller registrations are explicitly scoped.',
        ),
      );
    }

    if (matched.contains(WorkspaceArchetype.legacyPreNullSafety) &&
        matched.contains(WorkspaceArchetype.riverpodState)) {
      advisories.add(
        const SoftPriorAdvisory(
          archetypes: {
            WorkspaceArchetype.legacyPreNullSafety,
            WorkspaceArchetype.riverpodState,
          },
          message:
              'Pre-null-safety SDK constraint detected with Riverpod; '
              'Ritual doctor will pin upgrade suggestions to compatible versions.',
        ),
      );
    }

    return advisories;
  }
}
