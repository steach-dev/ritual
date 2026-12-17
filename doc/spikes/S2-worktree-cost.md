# S2 — Cost of a fresh worktree

**Verdict: PASS (cold path ~45 s < 90 s target). Recommended strategy: one persistent worktree per
repo, reset between tasks**, which keeps `.dart_tool` and makes codegen ~1.4 s.

## Setup
Synthetic mid-size app: `fixtures/flutter_riverpod_app` + 150 freezed models (157 Dart files),
generated files not committed (worst case). macOS arm64, Flutter 3.50.2, warm pub cache.

## Evidence
| Step | Time |
|---|---|
| `git worktree add` | 0.1 s |
| `flutter pub get --offline` (fresh worktree) | 2.1 s |
| `dart run build_runner build` cold (fresh worktree) | 31.1 s |
| same, with the main tree's `.dart_tool/build` copied in | 30.2 s (no gain) |
| `build_runner` no-op in an already-built tree | 1.3 s |
| reused worktree, 1 model changed, incremental build | 1.4 s |
| `flutter test` first run / second run | 11.5 s / 3.8 s |

Of the ~30 s cold build, **24 s is compiling build_runner's builders (AOT)**; freezed itself took ~2 s.
Copying the cache doesn't avoid the recompile.

## Decisions
- PREPARE uses a **persistent worktree** `.ritual/wt/` per repo: check out `ritual/<task>` from the
  base ref and remove untracked files except `.dart_tool` between tasks. Fresh `git worktree add`
  stays the fallback (e.g. when the persistent one is dirty or locked).
- **`--delete-conflicting-outputs` is removed** in build_runner 2.17 ("These options have been removed
  and were ignored"). The codegen command is plain `dart run build_runner build`; ARCHITECTURE updated.
  Ritual should read the resolved build_runner version before choosing flags.

## Not measured
Large apps (1k+ files) and Linux; re-measure with the eval repos (feat-020).
