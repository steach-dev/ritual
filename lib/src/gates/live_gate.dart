import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/gate.dart';

/// Where G12 leaves its screenshot; `build/` is ignored by git, so it is never committed.
const liveScreenshotPath = 'build/ritual/live.png';

/// What launching the app showed: its runtime errors and a PNG of the first screen.
typedef LiveRun = ({List<String> errors, List<int>? screenshot});

/// Builds and launches the app in [GateContext.root], observes it, and stops it.
typedef LiveLauncher = Future<LiveRun> Function(GateContext context);

/// G12 (Flutter with a `macos/` folder, `ui_targets` set): launches the real app and fails on
/// any runtime error, keeping a screenshot for the bundle.
class LiveGate implements Gate {
  LiveGate(this.profile, this.uiTargets, this.launch);

  final ProjectProfile profile;
  final List<UiTarget> uiTargets;
  final LiveLauncher launch;

  @override
  GateId get id => GateId.live;

  @override
  Future<GateResult> run(GateContext context) async {
    final screenshot = File(
      pathlib.join(context.root.path, liveScreenshotPath),
    );
    if (screenshot.existsSync()) screenshot.deleteSync();
    final reason = _skipReason();
    if (reason != null) return GateResult(id, Verdict.skip, detail: reason);

    final live = await launch(context);
    if (live.screenshot case final bytes?) {
      screenshot
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);
    }
    if (live.errors.isEmpty) return GateResult(id, Verdict.pass);
    return GateResult(
      id,
      Verdict.fail,
      detail: [
        'GATE live FAILED (${live.errors.length} runtime error(s))',
        for (final error in live.errors) '- ${_firstLine(error)}',
      ].join('\n'),
      failures: [
        for (final error in live.errors)
          (gate: id, file: 'app', code: _firstLine(error)),
      ],
    );
  }

  String? _skipReason() {
    if (!profile.usesFlutter) return 'not a Flutter project';
    if (uiTargets.isEmpty) return 'no ui_targets';
    if (!profile.platforms.contains(AppPlatform.macos)) {
      return 'no macos/ folder';
    }
    // shortcut: desktop macOS only (PLAN feat-022); add other hosts when a runner needs them.
    if (!Platform.isMacOS) return 'host is not macOS';
    return null;
  }
}

String _firstLine(String text) => text.trim().split('\n').first;
