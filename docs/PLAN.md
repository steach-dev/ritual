# Ritual — Roadmap, Implementation Plan, Evaluation, Risks

Companion to `PRD.md` and `ARCHITECTURE.md`. Feature IDs match `feature_list.json`.

## 1. Roadmap

The ordering principle: **ship the deterministic tools first, standalone.** `ritual verify` and the
index are useful from any agent on day one. They also become the foundation the autonomous loop
needs, and the eval suite can measure them before any orchestration exists.

| Milestone | Delivers | Standalone value | Features |
|---|---|---|---|
| **M0 Foundations** | Package, toolchain resolver, detector, fixtures, spikes | `ritual doctor` prints the profile | feat-001…004 |
| **M1 Understand** | `ritual init`, index, `find/similar`, context packs, MCP server | Any agent gets reuse candidates and clean context | feat-005…008 |
| **M2 Verify** | Gates G0–G7, G10–G11, digests, `ritual verify` | Human-as-compiler loop gone even in interactive use | feat-009…012 |
| **M3 Autonomy (MVP)** | Contract, runner, orchestrator, review, bundle, intake skill, skills pack | Bookend autonomy for Flutter + Dart packages | feat-013…019 |
| **M4 Prove it** | Eval suite, baseline comparison, cut/keep decisions | Evidence that Ritual beats a bare agent | feat-020 (starts in M1, gates MVP release) |
| **M3b Servers (MVP)** | Shelf + Dart Frog detection, server lifecycle + HTTP probes in G9, `dart_frog build` codegen trigger, `shelf`/`dart-frog` skills | Backend devs get the same verified loop | feat-023 |
| **P1 (post-MVP)** | G8 sweep hardening, live runtime gate via `dart mcp-server`; Serverpod (generate, migrations, Docker lifecycle, multi-package tasks); Jaspr (HTML probes) | Visual + live evidence; full-stack Dart | feat-021, 022, 024, 025 |
| **P2** | Second runner, browser checks for Jaspr client hydration | Vendor independence | not yet itemized |

MVP = M0–M4. Release criterion: PRD §7 metrics met on the eval suite.

## 2. Spikes first (de-risk before building on assumptions)

Results (2026-12-11): S1 PASS (wrapper test file, real fonts), S2 PASS (persistent worktree), S3 PASS
(mechanism; 20/20 deferred to feat-014), S4 PASS (count matching). Details in `docs/spikes/`.

| Spike | Question | Exit criterion | Fallback |
|---|---|---|---|
| **S1 sweep** | Can a generated `flutter_test_config.dart` rerun existing widget tests across sizes/text scales and catch overflow, chaining to a project's own config? | Works on 2 fixtures, one with its own config; also decide how sweep screenshots load real fonts (`flutter test` renders text in the Ahem block font, so images are unreadable as review evidence without it) | Implementer writes sweep loop from a snippet; G8 checks presence + pass |
| **S2 worktree cost** | Cold `pub get` + `build_runner build` time in a fresh worktree for a mid-size app | < 90 s, or a cache-copy strategy (`.dart_tool/build`) that gets there | Reuse a persistent per-repo worktree, reset between tasks |
| **S3 runner contract** | Can `claude -p` reliably return schema-valid JSON for plan/review, report token usage, and honor tool allowlists + MCP config? | 20/20 schema-valid plans on fixtures | Plan written to a file the agent must create; code parses it |
| **S4 baseline diagnostics** | Can analyzer diagnostics be reliably mapped to "changed lines" across edits (to ignore pre-existing debt)? | No false attribution on 10 seeded diffs | Compare diagnostic sets by (file, code, message) instead of line |

## 3. Technical implementation plan (build order)

Each item lists its done criterion; `feature_list.json` mirrors these.

1. **feat-001 Package skeleton**: `pubspec.yaml` (deps: args, analyzer, yaml, path, glob, dart_mcp, test), `bin/ritual.dart` with subcommand stubs, `analysis_options.yaml` (`lints/recommended` + strict casts). *Done:* `./init.sh` green, `ritual --help` lists commands.
2. **feat-002 Fixtures**: `fixtures/` with 4 tiny real projects: `flutter_riverpod_app` (freezed, go_router, layers), `flutter_bloc_app` (own `flutter_test_config.dart`, goldens), `dart_pkg`, `dart_cli`, `shelf_server` (router + JSON endpoint). Each has `pub get`-able lockfiles and one passing test. *Done:* each fixture's own tests pass via a test helper.
3. **feat-003 Toolchain + detector**: `ProjectProfile` from §3.1–3.2. *Done:* golden-file tests of the profile for all 4 fixtures; FVM path covered with a fake `.fvmrc`.
4. **feat-004 Spikes S1–S4**: results written to `docs/spikes/*.md`; ARCHITECTURE updated where a fallback was chosen. *Done:* each spike has a verdict + evidence.
5. **feat-005 Config**: schema, load/validate/write/diff for `ritual.yaml`. *Done:* round-trip tests; invalid configs give path-precise errors.
6. **feat-006 Index**: analyzer index, generated-file attribution, incremental update, `find/similar/importers/testsFor`. *Done:* tests on fixtures; perf check on a generated 2k-file project meets PRD FR-5.
7. **feat-007 `ritual init`**: detect → index → layer inference → questions → write config + `.gitignore` + baseline. *Done:* scripted-answer test produces expected `ritual.yaml` for each fixture; rerun shows diff, no overwrite.
8. **feat-008 Context packer + MCP server**: pack builder (§3.6) and `ritual mcp` tools (§3.10). *Done:* pack determinism test (same input → byte-identical), budget trimming test, no generated files in any pack; MCP tools callable from an MCP test client.
9. **feat-009 Gate framework + G0/G2/G3/G4**: runner, result types, digest format, baseline diagnostics. *Done:* seeded-defect fixtures (format drift, deprecated API, type error, edit to `.g.dart`, out-of-scope edit) each produce the expected verdict + digest snapshot.
10. **feat-010 G1 codegen**: trigger detection + run. *Done:* adding a freezed field without build fails analyze before G1 and passes after; trigger false-positive test (no annotations changed → skip).
11. **feat-011 G5 layers + G6 tests + G7 contract coverage**: import-graph check, affected-test selection, JSON reporter parsing, flake rerun, criterion-id mapping. *Done:* seeded fixtures for layer violation, failing test, flaky test (fails first run only), missing criterion test.
11b. **feat-027 Design-system awareness** (ARCHITECTURE §3.12): `FrameworkCategory.designSystem`, in-house candidates in `ritual init`, `ui.design_system` config, component/token marking + wrap map in the index, design-system rules in the context pack. New fixtures: `flutter_design_system_app` (workspace with an in-house `packages/app_ui`: components + `ThemeExtension` tokens) and `flutter_mix_app` (Mix 2 tokens + stylers). *Done:* profile/init goldens for both; wrap map `AppButton → FilledButton` in the index; pack names the design system.
12. **feat-012 G10 reuse + G11 style + `ritual verify` CLI**. *Done:* duplicate-widget seed flagged; hard-coded color seed flagged; raw `FilledButton` in the design-system fixture flagged with "use AppButton"; literal color in a Mix styler flagged; `ritual verify` prints a gate table and exits non-zero on blocking failure.
13. **feat-013 Contract**: schema + validation + `ritual task new|check|revise`. *Done:* validation tests incl. untestable criterion and empty scope rejection.
14. **feat-014 Runner**: `AgentRunner`, `ClaudeCodeRunner`, `FakeRunner` (scripted edits for tests). *Done:* S3 criteria hold; usage recorded.
15. **feat-015 Orchestrator**: state machine, worktree, plan validation, repair loop, breakers, resume, Ctrl-C. *Done:* FakeRunner scenarios: green first try; green after 2 repairs; same-fingerprint stop; budget stop; invalid plan twice; resume after kill.
16. **feat-016 Review stage**: findings schema, one-round repair on blocking findings. *Done:* FakeRunner scenario + schema rejection test.
17. **feat-017 Bundle**: writer per §3.9. *Done:* snapshot tests for green / blocked / aborted bundles.
18. **feat-018 Skills pack + selector**: 10 MVP skills, front-matter validation, version-range selection, project overrides. *Done:* selector tests on fixtures; each skill ≤ max_tokens; each names `prevents`.
19. **feat-019 Intake skill**: `ritual-intake` skill + MCP tools wired. *Done:* manual run on a fixture produces a valid contract in one question batch.
20. **feat-020 Eval suite** (see §4). *Done:* baseline vs Ritual report generated; PRD §7 targets evaluated; keep/cut decisions recorded for reviewer stage, each skill, G10, G11.
21. **feat-021 G8 ui-sweep** (hardened from S1) + a11y guidelines. *Done:* overflow seed caught at 360×640@2.0; passes after fix.
22. **feat-022 Live runtime gate (P1)**: via `dart mcp-server` launch_app/get_runtime_errors/widget_inspector/screenshot on macOS desktop target. *Done:* runtime exception seed caught; screenshot lands in bundle.
23. **feat-023 Probes gate G9 + server support (MVP)**: command probes for CLIs; Shelf + Dart Frog detection (ARCHITECTURE §3.11), `http_probes` in contract, server lifecycle in G9, `dart_frog build` codegen trigger, `.dart_frog/` excluded, `dart_frog_server` fixture added. *Done:* on `shelf_server` and `dart_frog_server` fixtures, a seeded wrong status and a seeded handler exception both fail G9 with the log in the digest; correct handlers pass; a `dart_cli` probe with the wrong exit code fails.
24. **feat-024 Serverpod (P1)**: detection across server/client/flutter members, `serverpod generate` trigger, generated globs, Docker lifecycle, migration check, multi-member task scope. *Done:* fixture task adding a model field + endpoint passes all gates; same task without migration fails the migration check.
25. **feat-025 Jaspr (P1)**: detection, `jaspr_builder` codegen, build + HTML probes. *Done:* seeded component rendering wrong text fails G9.

Ordering note: feat-021 is MVP-critical for the PRD's P-5 problem. It is listed after M3 only because
it depends on S1's verdict. If S1 passes, move it into M2.

## 4. Testing and evaluation strategy

### 4.1 Ritual's own tests (in `./init.sh`)
- **Unit/fixture tests** for every deterministic component (detector, config, index, packer,
  each gate, digest parsers, contract validation, bundle). Use snapshot files for digests and bundles.
- **Seeded-defect fixtures**: each gate has ≥ 1 fixture variant that must fail it and ≥ 1 that must pass.
- **Orchestrator tests with `FakeRunner`**: no LLM calls in CI. Scripted edits drive every state transition and breaker.
- Slow tests (real `flutter test`, real build_runner) tagged `@Tags(['slow'])`, run in CI nightly and before release.

### 4.2 Product evaluation (`eval/`, not in `init.sh`; costs tokens)
- **Repos**: 5 eval repos (Flutter Riverpod, Flutter Bloc, Dart package, Dart CLI, Dart Frog server), larger than fixtures (realistic size: 50–200 files).
  `[R]` Prefer pinned snapshots of real open-source Flutter apps if licenses allow.
- **Tasks**: ~30 tasks with a written contract and **hidden acceptance tests** the agent never sees.
  The mix is deliberate, so each PRD problem is exercised:
  features (12, of which 3 server endpoints), bug fixes (8, of which 2 server), plus traps: reuse-an-existing-widget (3), codegen-required (3),
  deprecated-API temptation (2), layout-overflow-prone UI (2).
- **Arms**: (A) baseline: same agent CLI, single session, given the contract text and told to run
  tests; (B) Ritual full; (C) ablations: no reviewer, no skills, no reuse gate, single-session Ritual.
- **Metrics per task**: hidden-test pass, bundle status, false-green, repair rounds, tokens, wall
  time, files touched vs reference diff, new duplicate symbols (index diff), new deprecation
  diagnostics, layer violations.
- **Runs**: 3 seeds per task per arm (agents are nondeterministic); report pass@1 mean and pass^3 (all three pass).
- **Decision rule**: a component that doesn't move a metric in ablation (C) gets cut or made opt-in.
  This is how "don't invent features" is enforced after launch too.

**As built (feat-020).** Authored repos, pinned and resolved offline (`eval/repos/`): `dart_text`
(Dart package, 51 files), `ledger_cli` (args CLI, 58), `notes_api` (Dart Frog, 31), `habits_app`
(Flutter Bloc, 32), `recipes_app` (Flutter Riverpod + freezed + go_router, 40). Three are below the
50-file target; tasks were sized to them rather than padding the repos.
30 tasks in `eval/tasks/<id>/` (`task.yaml` repo + category, `contract.yaml`, `hidden/` tests,
`reference/` solution incl. regenerated `*.freezed.dart`), in exactly the mix above.
- `dart run eval/check.dart [ids]` (free): contract valid, hidden tests fail on the base repo, pass
  with the reference, and the reference keeps the repo's own tests green.
- `dart run eval/run.dart --tasks … --arms A,B,C1..C4 --seeds N --budget-usd X --max-total-usd Y
  --out DIR`: resumable (`results.jsonl`), stops at the spending cap; harness errors go to `errors.log`.
- `dart run eval/report.dart DIR`: `report.md` with PRD §7 targets (B vs A), per-arm table,
  pass@1 by category and ablation keep/cut suggestions.
- Ablations use `RunOptions` (`review`, `skills`) on the orchestrator; C3 drops the reuse gate from
  the contract; C4 is one implement session with pack, skills and Ritual MCP, gates judged once.
- Smoke run (4 `dart_text` tasks × A, B × 1 seed, $1.29): both arms passed everything, so those
  tasks did not discriminate; the other 26 were written harder (multi-file, traps).

## 5. Risks, assumptions, open questions

### Risks
| Risk | Impact | Mitigation |
|---|---|---|
| Claude Code CLI flags/output change | Runner breaks | Runner isolated behind one interface; S3 contract test in nightly CI against the installed CLI |
| Cold worktree builds too slow (pub get, build_runner, flutter test compile) | Runs take too long; users give up | S2; persistent worktree fallback; affected-tests-first |
| Overflow sweep not feasible generically | P-5 only partly solved in MVP | S1 fallback (agent-written sweep); live gate in P1 |
| Gates too strict on legacy repos (pre-existing warnings, failing tests) | Every run "fails" | Baseline at PREPARE; only new diagnostics/failures count |
| Agent games G7 (criterion-named test that asserts nothing) | False greens | Reviewer checks criterion tests specifically; eval false-green metric watches it; hidden tests in eval |
| Token cost of 4–8 fresh sessions per task | Expensive | Packs are budgeted; measured per stage; target ≤ baseline tokens per *successful* task |
| Flaky widget tests cause repair loops | Wasted budget | Rerun-once flake detection; fingerprint breaker |
| Scope gate too narrow for legit fixes (e.g. shared widget needs a param) | Blocked runs | Planner may request scope widening in plan.json; allowed only for files listed by path and reported prominently in bundle |

### Assumptions (to confirm, mostly by the research agent)
- A1 [R] Primary users are Flutter app engineers on existing codebases, not greenfield.
- A2 [R] Riverpod, Bloc, go_router, freezed, json_serializable cover the majority of serious Flutter apps.
- A2b [R] Among Dart backends, Dart Frog and Shelf cover most standalone servers and Serverpod most full-stack-Dart teams; research should confirm Serverpod's share before deciding whether to move it into MVP.
- A3 [R] Users accept a worktree/branch flow and a few minutes per task in exchange for not babysitting.
- A4 Claude Code is the right first runner (it's what this team uses); others follow demand.
- A5 Widget tests at multiple surface sizes catch most real overflow bugs without a device.
- A6 The `dart mcp-server` tool set (verified present in Dart 3.14.2 on this machine) stays stable enough to build P1 on.

### Unresolved questions (need a human decision)
1. **Distribution model**: open source (pub.dev) or commercial? It affects runner choices and telemetry.
2. **Contracts in git?** Committing `.ritual/tasks/` gives traceability but adds noise. Default proposal: not committed; the bundle summary goes in the commit message.
3. **Reviewer default**: on until the eval says otherwise (proposed), or off until proven?
4. **Windows support**: when? (worktrees, FVM and process handling all differ)
5. **Research findings**: the PRD's [R] items and the eval targets should be revisited once they arrive. The roadmap order may change if research shows that, for example, deprecated APIs dominate over layout bugs.
6. **Model choice per stage** (e.g. cheaper model for review/plan?): defer until eval cost data exists.
