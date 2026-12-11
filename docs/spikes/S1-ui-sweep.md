# S1 — UI sweep (G8): rerun existing widget tests across surfaces

**Verdict: PASS, with a different mechanism than planned.** Ritual does not rewrite
`flutter_test_config.dart`. It generates one wrapper test file in the worktree's `test/` that imports
the project's test files and reruns each `main()` inside a group per surface.

## Mechanism (proven)
```dart
// test/ritual_sweep_test.dart — generated in the worktree only, never committed
import 'counter_test.dart' as counter_test;          // one import per selected test file
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    goldenFileComparator = _CaptureAll();             // layout check, not pixel check
    await loadRealFonts();                             // Roboto + MaterialIcons from $FLUTTER_ROOT
  });
  for (final surface in surfaces) {                    // e.g. 360x640@1.0, 360x640@2.0, 1280x800@1.0
    group('[sweep ${surface.label}]', () {
      setUp(() { view.devicePixelRatio = 1; view.physicalSize = surface.size;
                 platformDispatcher.textScaleFactorTestValue = surface.textScale;
                 addTearDown(resetBoth); });
      counter_test.main();
    });
  }
}
```

## Evidence (scratch copy of `fixtures/flutter_bloc_app` + a `LabelRow` overflow seed)
| Run | Result |
|---|---|
| Plain `flutter test` (800x600) | 3/3 pass: the overflow is invisible |
| Sweep, Ahem font | fails at 360x640@1.0 (155 px) **and** @2.0 (645 px) |
| Sweep, real Roboto loaded | passes @1.0, fails @2.0 with `RenderFlex overflowed by 112 pixels` |
| Project's own `flutter_test_config.dart` | ran under the wrapper (marker printed once): Flutter applies the nearest config to the wrapper automatically, so chaining is free |
| Project golden test inside the sweep | passes at every size (comparator replaced in the wrapper only) |
| Captured image with real fonts | readable (text and icons rendered), unlike the Ahem block output |

## Decisions
- **Load real fonts in the sweep.** Ahem glyphs are 1 em squares; they over-report overflow
  (the @1.0 failure above is a false positive) and make images useless as review evidence.
  Fonts come from `$FLUTTER_ROOT/bin/cache/artifacts/material_fonts`; project fonts declared in
  pubspec `fonts:` must be loaded too (feat-021).
- **Selected test files** = tests for `ui_targets` / criterion tests (G7), not the whole suite.
- Wrapper replaces `goldenFileComparator` for its own isolate only; project goldens are unaffected.

## Open for feat-021
- Images exist only for tests that call `matchesGoldenFile`. Capturing every swept test needs a
  capture hook (e.g. `addTearDown` + `tester.runAsync` on the root render object) — not yet proven
  (moves to the bundle, feat-017).
- a11y guidelines inside the sweep — **done in feat-021**: a `AutomatedTestWidgetsFlutterBinding`
  subclass wraps each widget test's body in `runTest` and evaluates the tap-target, label and
  contrast guidelines while the tree is mounted; they only read `tester.binding`, so a stand-in
  tester is enough. An unlabeled `GestureDetector` fails at every surface.
