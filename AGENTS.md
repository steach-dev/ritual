# Ritual — agent instructions

Ritual is a Dart CLI + MCP server that runs AI coding agents on Dart/Flutter tasks with
deterministic gates: human aligns at the start, agents execute, human reviews evidence at the end.

**Phase: planning complete, implementation not started.** The blueprint is the source of truth:
- `docs/PRD.md` — what and why, MVP scope, non-goals
- `docs/ARCHITECTURE.md` — components, workflows, agent roles, skills, boundaries
- `docs/PLAN.md` — roadmap, build order, testing/eval, risks, open questions
- `docs/RELEASE.md` — public release checklist; `docs/WRITING.md` — how user docs are written (Diátaxis)

## Startup
1. `pwd` — must be the Ritual repo root.
2. Read this file, then the doc section relevant to your feature.
3. `./init.sh` — if baseline verification fails, fix that first and nothing else.
4. Read `feature_list.json`; pick the first `not-started` feature whose dependencies are `done`.
5. Read `progress.md`; `git log --oneline -5` (once the repo is a git repo).

## Working rules
- One feature at a time. Mark it `in-progress` before starting.
- Stay inside the feature's done criterion. A change the docs don't call for → update docs first, or ask.
- Do not rebuild what `dart mcp-server`, `dart analyze`, `dart fix`, `dart test`, `flutter test`
  or `build_runner` already do. Ritual calls them and interprets their output.
- If code can decide it, code decides it. LLM calls are only for planning, writing code, and review.
- Never edit `*.g.dart`, `*.freezed.dart`, or other generated files by hand, in Ritual or in fixtures.
- Every non-trivial component ships with tests against `fixtures/` projects.
- Leave the repo so `./init.sh` passes.

## Code rules (enforced by `./init.sh`)
- Follow the `/dart-review` rules strictly: the lint set and metric limits in `analysis_options.yaml`
  (cyclomatic ≤ 20, params ≤ 5, nesting ≤ 5, ≤ 50 SLOC per function), no 1–2 char local,
  parameter or import-prefix names (`package:path` is `as pathlib`, not `as p`), no copy-pasted bodies, format-clean, no `print` (write to `stdout`/`stderr`).
- Package imports only (`package:ritual/...`), never relative imports in `lib/`
  (`always_use_package_imports` lint).
- No stringly-typed data: closed sets of values are enums, lookup tables are enums or classes that
  carry their data, fixed-key maps are records or classes. Strings only at external boundaries
  (pubspec/yaml keys, CLI text), and JSON output is built in exactly one `toJson()` of a typed class,
  never as nested map literals assembled inside command or business logic.

## Testing rules (naming enforced by `test/test_style_test.dart`)
- **Given-When-Then, strictly.** `group('Given …')` › `group('When …')` › `test('Then …')`.
  Given setup and the When action run in each group's `setUp`; the `test` body holds only the
  Then assertion. One When per group, one outcome per Then (split a test that checks two things).
- **Useful or deleted.** Every test must be able to fail on a plausible bug; name that bug before
  writing it. Don't test what the type system or analyzer already guarantees, trivial getters, or
  constants.
- **Behavior, not implementation.** Go through the public API and assert observable results, so a
  refactor that keeps behavior keeps tests green (resistance to refactoring).
- **Hermetic and fast.** Temp dirs (`tempDirPerTest`), no machine state (e.g. `~/.fvmrc`), no
  network, no sleeps. Slow tests carry `@Tags(['slow'])`.
- **Informative failures.** Use `reason:` when the matcher alone wouldn't explain what broke.
- Expected outputs (profiles, digests, bundles) are golden files, refreshed with `UPDATE_GOLDENS=1`.

## Definition of done
Behavior implemented to the feature's done criterion; `./init.sh` ran green; evidence (command +
relevant output) recorded in the feature's `evidence` field and `progress.md`; docs updated if
behavior differs from the blueprint.

## End of session
Update `progress.md` (state, decisions, blockers, next step) and `feature_list.json` status/evidence.
Commit once green.

## Verification
`./init.sh` = `dart pub get` → `dart format --set-exit-if-changed .` → `dart analyze --fatal-infos`
→ `dart test`. Eval suite (`eval/`) runs separately: see `docs/PLAN.md` §Testing.

## Escalation
Unclear requirement or architecture conflict → check `docs/`, then ask the user.
Same failure after 3 attempts → record in `progress.md` Blockers and stop for human review.
