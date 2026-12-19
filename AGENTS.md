# Ritual — agent instructions

Ritual (`ritual_cli`) is a Dart CLI and MCP server that gives AI coding agents project-aware Dart
and Flutter intelligence (symbol index, conventions, framework skills) and deterministic
verification gates (`ritual verify`, stop hooks, and optional autonomous `ritual run`).

User documentation lives in `site/src/content/docs/` (published at https://ritual.steach.dev).

## Working rules
- Do not rebuild what `dart mcp-server`, `dart analyze`, `dart fix`, `dart test`, `flutter test`
  or `build_runner` already do. Ritual calls them and interprets their output.
- If code can decide it, code decides it. LLM calls are only for planning, writing code, and review.
- Never edit `*.g.dart`, `*.freezed.dart`, or other generated files by hand, in Ritual or in fixtures.
- Ship tests (against `fixtures/` where appropriate) for every behavioral change.
- Leave the repo so `./init.sh` passes.

## Code rules (enforced by `./init.sh`)
- Follow the lint set and metric limits in `analysis_options.yaml` (cyclomatic ≤ 20, params ≤ 5,
  nesting ≤ 5, ≤ 50 SLOC per function), no 1–2 char local, parameter or import-prefix names
  (`package:path` is `as pathlib`, not `as p`), format-clean, no `print` (write to
  `stdout`/`stderr`).
- Package imports only (`package:ritual_cli/...`), never relative imports in `lib/`
  (`always_use_package_imports` lint).
- No stringly-typed data: closed sets of values are enums, fixed-key maps are records or classes,
  and JSON output is built in typed `toJson()` methods.

## Testing rules (naming enforced by `test/test_style_test.dart`)
- **Given-When-Then, strictly.** `group('Given …')` › `group('When …')` › `test('Then …')`.
  Given setup and the When action run in each group's `setUp`; the `test` body holds only the
  Then assertion.
- **Behavior, not implementation.** Go through the public API and assert observable results.
- **Hermetic and fast.** Temp dirs (`tempDirPerTest`), no machine state (e.g. `~/.fvmrc`), no
  network, no sleeps. Slow tests carry `@Tags(['slow'])`.
- Expected outputs (profiles, digests, bundles) are golden files, refreshed with `UPDATE_GOLDENS=1`.

## Verification
- `./init.sh` runs `dart pub get` → fixture `pub get` → `dart format --output=none --set-exit-if-changed .`
  → `dart analyze --fatal-infos` → `dart_code_linter:metrics` → `dart test`.
- Docs site: `cd site && npm run build`.
