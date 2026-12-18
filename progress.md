# Progress

## Current State
- Last updated: 2026-12-17
- Released: 1.0.0 is on pub.dev as `ritual_cli` (command `ritual`), tag `v1.0.0` at `3f79b75`, GitHub release published. pub.dev refused the name `ritual` as too similar to `rituals`.
- Release evidence: `./init.sh` +327 tests passed before the merge; `dart pub global activate ritual_cli` into an empty cache, then `ritual init` and `ritual verify` on a copy of fixtures/dart_pkg passed. Not run: `ritual run` from the hosted install, or an install on another machine.
- Since the release: `ritual_cli` belongs to the `steach.dev` publisher. `ritual run` from the pub.dev install went green on a new pure Dart package (task `initials`, 3 criteria, review no findings, $0.40 of a $2 cap, 35 s; `dart test` on the branch: 4 passed); another machine and a Flutter project are untested. Release automation is on `main` (release-please with the `ritual-release` App, publish.yaml, `pub.dev` environment, `v*` tag rule, pub.dev automated publishing); the first Release run passed. The publish workflow has not run yet. macOS CI is cancelled if no runner starts it in 5 minutes, and only the Linux check is required.
- Next: ship the first `fix:`/`feat:` release through the pipeline; feat-030 docs deploy.
- Phase: MVP built except the eval results; P1 in progress.
- feat-020 eval suite: in progress, parked until the user approves paid runs.
- feat-024: task scope now covers sibling client/flutter packages (changes, G0, G4, commit). Left: G6 in siblings, index of siblings, fixture and done-criterion run.
- feat-022 live gate (G12): done. Real `ritual verify` run caught a seeded StateError and wrote a readable screenshot; bundle copy covered by test.
- feat-025 Jaspr: server mode in G9 + `body_contains` probes + `fixtures/jaspr_app`; a seeded wrong text fails G9. Static/client modes need jaspr_cli (not supported).
- feat-024 Serverpod (partial): `serverpod generate` trigger and migration check built; G9 brings compose services up and down around the server (tested with a fake docker, not a real Serverpod app). G6 tests run with the services up too. Left: fixture.

## Done
- Harness: AGENTS.md, CLAUDE.md, init.sh, feature_list.json, progress.md
- Blueprint: doc/PRD.md, doc/ARCHITECTURE.md, doc/PLAN.md
- feat-001 package skeleton: `ritual` CLI with 9 stub commands (exit 70 = not implemented)
- feat-002 fixtures: 5 real projects in fixtures/ with locked deps; run by test/fixtures_test.dart (tag `slow`, ~12 s, part of init.sh)
- feat-003 detector + toolchain: `ProjectProfile` (kind, frameworks, SDK constraints from pubspec and lockfile, codegen, test setup, lints, workspace), FVM-aware `Toolchain`, `ritual doctor`
- feat-005 config: typed RitualConfig model, validating reader (all errors, exact paths), YAML writer, refuse-overwrite write, path-level diff
- feat-006 index: syntactic symbol index + import graph (`.ritual/index.json`), widget/provider kinds, generated-part attribution, hash-incremental, find/similar/importers/testsFor; `ritual index`, `ritual find`. 2k files: 0.24 s cold, 0.11 s incremental (FR-5: 60 s / 5 s)
- feat-008 context + MCP: `ritual context` (deterministic budgeted pack: goal, rules + AGENTS.md/CLAUDE.md, related files, 1-hop signatures, reuse candidates; trimmed from the bottom) and `ritual mcp` (dart_mcp; tools find/similar/context/conventions/dependents); `openProject` shared by all commands; init offers the AGENTS.md Ritual section; lib uses package imports only (lint)
- feat-013 task contract: `Contract` model + `parseContract` (shape, every error at its path) + `checkContract` (untestable criteria, probe links, scope folders, UI targets); `ritual task new|check|revise`; MCP `ritual_contract_check`; `TaskScope` shared with G0; YAML node/writer moved to lib/src/yaml/yaml_doc.dart (config and contract share it)
- feat-014 runner: `AgentRunner`, `ClaudeCodeRunner` (S3 flags, prompt on stdin, per-stage tool boundaries, subtype → outcome, usage summed from modelUsage), `FakeRunner` (scripted edits), plan schema + structural `parsePlan`; paid acceptance `eval/runner_plans.dart`: 20/20 valid, $0.816
- feat-018 skills: 10 MVP skills in lib/skills (front matter validated: stages, `prevents` required, body ≤ max_tokens, applies_when dependency/version/flutter), `selectSkills` by stage + profile with `.ritual/skills` overrides
- feat-021 G8 sweep: generated wrapper (imports the swept test files, reruns each `main()` per surface, Roboto/MaterialIcons + pubspec fonts, golden comparator replaced), a11y guidelines through a binding subclass, overflow/accessibility/test_failed codes; test prints now part of each failing test's error (G6 digests too)
- feat-023 G9 probes + server support (dart_frog_server fixture: file routes, mocked RequestContext tests, `file_names` lint off for `[id].dart`): command probes, Shelf/Dart Frog server lifecycle (free port, `PORT`, 60 s start, SIGTERM→SIGKILL), status + JSON subset, uncaught-error log scan, log tail in the digest; Dart Frog codegen trigger + generated globs; G1 reports a codegen tool that can't start
- feat-012 G10 reuse (new declarations vs base, `similar()` matches, design-system components first) + G11 style (literal colors/font sizes and wrapped widgets on added lines, theme/design-system files exempt, Mix-aware advice); `ritual verify` (gate table, exit 1 when blocked, base-worktree analyzer baseline, `--task` contract scope/criteria/gates); MCP `ritual_verify`; ChangeSet leaves out `.ritual/`
- feat-027 design systems: `FrameworkCategory.design` (mix, forui, shad/shadcn_ui, shadcn_flutter, moon_design, fluent_ui, macos_ui); profile `local_packages` (path deps + workspace members) indexed as project code with package-import resolution; parser records `builds` and `token` symbols (index format 2); `ui.design_system` config; `DesignCatalog` (components, tokens, wrap map, rules) in the pack and `ritual_conventions`; init proposes in-house (local package or lib/ folder) over known packages, one yes/no question. Fixtures flutter_design_system_app + flutter_mix_app
- feat-011 G5 layers (LayerMap over the current index, changed files only), G6 tests (`--reporter json` parser, affected tests then full suite, ≤ 5 failing tests rerun by name: pass on rerun = flaky warn), G7 contract coverage (criterion id at the start of a test name, flaky evidence rejected; shared `TestReport`); `Criterion`/`CriterionCheck` in lib/src/contract (feat-013 builds on them); GateContext gains the parser + `currentIndex()`
- feat-010 G1 codegen: `codegenCommand` (config override, else `dart run build_runner build` when the profile uses codegen); runs when a changed file has a part/import directive to a generated file, or build.yaml changed; digest = build_runner `E <builder> on <file>:` blocks. A fresh project copy pays ~30 s to compile the builder
- feat-009 gates: `runGates` (blocking failure skips the rest), failure fingerprint, `ChangeSet.fromGit` (diff + untracked + added lines), G0 guard (generated file only with its source or build.yaml, scope globs, denied deps + lockfile), G2 format / G3 fix (per-file `dart fix`, content-diff detection, warn), G4 analyze (machine format, (file, code, message) multiset baseline, deprecations on added lines at any severity, digest with context capped at 8000 chars)
- feat-007 `ritual init`: proposal from profile + index (feature-first layers with existing violations shown, platform-based sweep surfaces, trait-protected globs), one question batch with scripted-answer support, diff-and-confirm on rerun, .gitignore runtime paths
- feat-026 project traits: `ProjectTrait` (8, each with `prevents`) + `AppPlatform` in the profile; Framework gains redux/stacked and more signal packages; doctor reports pre-null-safety projects as unsupported. Archetype research moved to doc/research/
- feat-004 spikes: all four PASS (doc/spikes/); design updated: sweep = generated wrapper test + real fonts, persistent worktree, runner flags, (file, code, message) baseline
- feat-015 orchestrator: `ritual run <task> [--resume] [--base]` (last stub gone): persistent worktree `.ritual/wt` on `ritual/<task>`, plan → code-checked plan (scope globs, reuse symbols exist, `A1:`-named test per by-test criterion; one re-plan with the errors) → implement → gates (`runGatesOn`, analyzer baseline cached per run) → repair loop with breakers (same fingerprint, growth two rounds, repair rounds, USD budget, wall clock, runner failure twice) → single commit; state saved each step, Ctrl-C aborts (exit 130)
- feat-016 review stage: `Finding` (criterion|null, blocking|note, file, line, text), `findingsSchema`, `parseFindings` (every problem at its path); orchestrator `review` step after the first green gates, one repair round on blocking findings, no second review, invalid answer = failed stage
- feat-017 bundle: `.ritual/runs/<task>/<n>/bundle.md` (status, goal, branch, criteria → evidence, diff stat, gate table with durations, warnings, review findings, plan decisions, repair rounds + last failure, cost per stage + wall clock) and diff.patch/plan.json/findings.json/stages.json; RunState now typed for it (`StageResult`, `GateRecord`, `TestOutcome` round-trip JSON)
- feat-019 intake: `ritual-intake` Claude Code skill (lib/agent_skills), `installIntake` (skill into .claude/skills, ritual into .mcp.json, user entries kept) offered by `ritual init`, `ritual task new --agent` (interactive claude with skill + Ritual MCP, then task check); shared `mcpConfigJson`. Acceptance: real headless run on dart_pkg → one question batch → valid contract ($1.03)
- Code rules: /dart-review lint set + metric limits enforced by analysis_options.yaml and init.sh (dart_code_linter)
- Docs: Shelf + Dart Frog server support added to MVP (feat-023), Serverpod + Jaspr in P1 (feat-024/025); ARCHITECTURE §3.11

## In Progress
- feat-020 eval suite. Harness in `eval/` (run.dart, check.dart, report.dart, src/), arms A/B/C1-C4 via the orchestrator's `RunOptions` seam. Phase 2 done: 5 authored repos (`dart_text`, `ledger_cli`, `notes_api`, `habits_app`, `recipes_app`; 31-58 files each) and 30 tasks in the PLAN §4.2 mix (features 12/3 server, fixes 8/2 server, reuse 3, codegen 3, deprecation 2, overflow 2). All 30 pass `eval/check.dart` (hidden tests fail on base, pass with reference, reference keeps the repo suite green). Smoke run (4 dart_text tasks x A,B x 1 seed, $1.29) showed those 4 too easy; the other 26 are multi-file or trap tasks. Next: the full paid run needs user approval, then keep/cut decisions.
- feat-020 full A/B run (30 tasks x A,B x 3 seeds, `eval/results/full-ab/`, gitignored) is partial: 103 of 180 runs real ($21.09). 77 zero-token rows from the usage limit were removed (backup `results.jsonl.bak`) so a rerun fills them. Fixed since: a usage-limit reply now fails the stage and stops the eval; plan `reuse` entries with members or notes are no longer rejected. `report.md` predates the cleanup: don't cite it. No paid runs until the user says so (user, 2026-12-17). Open: rerun B runs recorded before the reuse fix?
- `eval/check.dart` runs serially and takes ~6 min a task (two workspaces, three cold test runs); check only the tasks you change.
- Task rule learned in the smoke run: hidden tests check only what the contract states (text-initials asserted an unstated apostrophe rule and both arms failed it; the contract now states it).

## Next
1. Human review of the blueprint; answer PLAN §5 "Unresolved questions".
2. Fold in research-agent findings (items marked [R]).
3. Finish feat-024 (G6 and index for sibling packages, fixture), then feat-020's paid runs and keep/cut decisions; code review and merge to main (the branch now holds four features).
4. Design systems added to the plan (PRD P-8, ARCHITECTURE §3.12, feat-027 before feat-012): known packages (Mix 2, forui, shadcn_ui, …) and in-house component packages; G11 becomes design-system aware. Material/Cupertino are now also standalone packages (`material_ui`/`cupertino_ui`) and count as the baseline.

## Blockers / Risks
- A sweep (G8) test that times out leaves its `flutter test` child running (it ignores SIGTERM); such orphans stalled a later init.sh for hours. Kill the child on timeout/cancel (fold into feat-017 or a fix).
- G9 on Dart Frog needs `dart_frog_cli` on PATH (installed on this machine: 1.2.16, user-approved); without it G9 fails with the build error and G1 with "could not start dart_frog".
- Research findings not received yet; [R] assumptions are unconfirmed (incl. A2b: Serverpod share).
- This machine: `~/.fvmrc` pins Flutter 3.44.0 (not set up) for everything under ~; `fvm flutter` would fail on the fixtures (need >=3.47). init.sh uses PATH flutter 3.50.2. User's call whether to change the pin.
- dart-review.sh copies only lib/bin/test, so fixture-based tests fail inside its copy (tool limitation, not a defect).
- Test-rendered screenshots use the Ahem block font; readable UI evidence needs real fonts (added to spike S1).

## Decisions Made
- Intake skill ships in Claude Code's SKILL.md format (lib/agent_skills), separate from Ritual's stage skills: different consumer (the user's agent) and front matter. Init installs it with default yes; it never overwrites an edited skill or an existing `ritual` MCP entry.
- Review-style init question (moved to feat-017) is still open: the docs never say what it changes in the bundle. Ask the user before building it.
- `package:path` is imported `as pathlib`, never `as p` (user flagged the one-letter prefix as a smell; AGENTS.md short-name rule now covers import prefixes).
- The stage-failure counter resets only once a stage's output is accepted (plan parsed, edits made, findings valid), so a reviewer that keeps answering off-schema is blocked after two tries.
- Run budgets come from the main checkout's config, not the worktree's: `.ritual/` is usually gitignored, so the worktree may not have it. A denied-path edit is caught by G0 plus the same-fingerprint breaker instead of its own counter. `ritual run` keeps no stub machinery (`notImplementedExitCode` removed with the last stub).
- Ritual is written in Dart. Context: needs package:analyzer. Alternative: TS/Python (rejected: poor Dart parsing).
- Drive existing agent CLIs, starting with Claude Code. Alternative: own agent loop (rejected: generic, not our edge).
- Reuse `dart mcp-server` for runtime/tooling. Verified present in Dart 3.14.2 locally. Alternative: own DTD client (rejected).
- Orchestration is a code state machine; LLMs only plan/implement/repair/review.
- Deterministic tools ship first (M1–M2) so they are useful standalone before autonomy exists.
- Fixtures live in top-level `fixtures/`, not `test/fixtures/`: `dart test` would otherwise discover the fixtures' own tests. Docs updated.
- Index is syntactic (`parseString`), not `AnalysisContextCollection`: declarations and import edges need no resolution, each file re-parses alone, and 2k files index in 0.24 s. Cost: widget/provider kinds are name-based (superclass name, `…Provider` initializer), not type-checked. ARCHITECTURE §3.4 updated. Cache entries are reused by hash alone, so `ProjectIndex.formatVersion` must be bumped when parser output changes.
- Init: no baseline smoke run (PREPARE baselines per run, so an init baseline would go stale); review-style question moved to the bundle feature (feat-017), its only consumer.
- Repo: pushed to github.com/steach-dev/ritual (private).
- Archetypes: profile the project, ask the person. Seniority/background aren't inferable from code (a codebase reflects its team and history) and AI benefit by seniority is inconsistent across studies, so Ritual detects project traits and asks review style at init. The user-supplied archetype.dart was not merged as-is: it duplicated ProjectKind/Framework, its official-MVVM matcher excluded provider (which Flutter's MVVM case study uses), it required the `flutter` SDK dep that the detector deliberately omits, and half its effects were scaffolding (a non-goal). Its `prevents` strings seed future skills.
- Backends: Shelf + Dart Frog in MVP (single process, HTTP probes reuse the probe gate); Serverpod P1 (Docker DB, `serverpod generate`, migrations, 3-package tasks); Jaspr P1 (needs browser for hydration).
- Flutter fixtures use `package:material_ui/material_ui.dart`: `package:flutter/material.dart` is deprecated since Flutter 3.47. Found by the analyzer when the fixtures were first written from memory: a live example of PRD problem P-3.
- Lookup data is typed (`Framework`, `CodegenBuilder` enums; `SdkConstraints` record), never string tables: user rule, see AGENTS.md Code rules.
- Commits carry no Co-Authored-By trailer (user request); history rewritten to remove existing ones. Backup refs under refs/original/ until the user confirms.
- ritual.yaml stores decisions only (layers, overrides, sweep surfaces, budgets, runner); detected facts are re-read each run. Budgets in USD to match --max-budget-usd.
- Tests follow strict Given-When-Then (group/group/test with setUp for Given and When) and the usefulness rules in AGENTS.md; naming is enforced by test/test_style_test.dart. Sources: Google TotT "What Makes a Good Test?", Khorikov's four pillars, Fowler's GivenWhenThen.
- FVM pin is reported by the toolchain, not the profile: it comes from the machine (e.g. `~/.fvmrc`), and keeping it out makes profile goldens machine-independent.
- Version check covers pubspec.lock `sdks:` too: on this machine pubspec `^3.9.0` passed while the lockfile needed Dart >=3.13.
- Only `args` added as a runtime dep; analyzer/yaml/dart_mcp etc. are added by the features that need them.

## Files Modified
feat-003: lib/src/{detect/detect.dart,toolchain/toolchain.dart,commands/doctor.dart}, lib/src/cli.dart, test/detect_test.dart, test/goldens/profile_*.json, analysis_options.yaml, init.sh, AGENTS.md, pubspec (yaml, pub_semver, dart_code_linter).
feat-002: fixtures/**, test/helpers/fixtures.dart, test/fixtures_test.dart, dart_test.yaml, docs (fixture path + backend support), feature_list.json (feat-023..025).
feat-001: pubspec.yaml, analysis_options.yaml, bin/ritual.dart, lib/src/cli.dart, test/cli_test.dart, .gitignore

## Evidence of Completion
- feat-019: real intake run on dart_pkg → one question batch → `Contract title-case is valid.`; ./init.sh → `+277: All tests passed!`; mutations 8/8 caught.
- feat-017: ./init.sh → `+268: All tests passed!`; bundle goldens (green/blocked/aborted) + run-writes-bundle scenario; mutations 8/8 caught.
- feat-016: ./init.sh → `+263: All tests passed!`; review scenarios + schema rejection green; mutations 9/9 caught.
- feat-015: ./init.sh → `+258: All tests passed!`; orchestrator scenarios (6 PLAN + abort) green; mutations 9/9 caught.
- feat-003: ./init.sh → analyze clean, metrics 0 violations, `+34: All tests passed!` (GWT rewrite); dart-review.sh sections 1,4,6–19 clean.
- feat-002: `dart test -t slow` → `+6: All tests passed!` (~12 s); each fixture `dart analyze` → No issues found.
- feat-001: `./init.sh` → analyze 'No issues found!', `+2: All tests passed!`; `ritual --help` lists all 9 commands.

## Notes for Next Session
- Next is feat-006; spike results (feat-004) come before building gates on S1–S4 assumptions.

## 2026-12-17: release preparation
- Release step 2 done: 1.0.0, SDK ^3.14.0, docs/ renamed to doc/, .pubignore; `dart pub publish --dry-run` had 0 warnings.
- Added: CI workflow (not run yet), doc pages, llms.txt, safety, contributing and security pages, tool check in `ritual doctor`.
- Fixed: `runner.model` in ritual.yaml was never passed to Claude Code.
- feat-024: sibling package tests and symbols done; a real Serverpod fixture is left.
- Next: run CI, clean install on another account, paid runs (need approval).

## 2026-12-17: documentation site (feat-029, issue #10)
- User pages moved from doc/ to site/src/content/docs/ (Astro Starlight, Diátaxis). Design and evidence: doc/DOCS_SITE.md.
- `./init.sh` green (+320); site build validates links and needs Node 22 (`cd site && npm ci && npm run build`).
- PR #9 edits commands.md, safety.md and README.md at their old paths: whichever merges second should check git carried the edits to the new paths.
- Next: feat-030 deploy (needs approval to enable GitHub Pages). It goes before the pub.dev publish.
- Later the same day: site rebuilt around a landing page, quickstart, free tutorial, concepts, per-gate reference and help (feat-031, modelled on Codex/Claude Code/Aider/Ruff docs). Tutorial outputs come from a real run.
- Found while writing docs: a project skill in .ritual/skills that fails to parse is skipped silently (lib/src/run/orchestrator.dart `_skills` drops the errors).
- Agent tutorial added from a paid run the user approved (cap $2, spent $0.40, sonnet).

## 2026-12-18: docs review for humans and agents (branch docs/38-site-upgrade)
- G7 counts only tests in files the change touched (`TestReport.touched`/`evidence`), so an earlier task's `A1:` test cannot prove a new task's A1. The user chose this over unique ids. ARCHITECTURE §G7 updated.
- Project skills that fail to parse are now reported: a `toolchain.problems` entry in `ritual doctor`, and `Skill not loaded:` on stderr when `ritual run` starts. Closes the silent-skip note above.
- `init`, `doctor` and `index` take `--project <dir>` like the other commands; the positional folder still works.
- Site: `.md` output fixed (tabs, blank lines, fence options, asides kept as quotes), `llms.txt` grouped by section with a "For AI agents" block, every page has a description, `<link rel="alternate" type="text/markdown">` on every page, `robots.txt`. Root `llms.txt` now points at the site.
- New how-to: use Ritual with any agent (AGENTS.md snippet; MCP config for Gemini CLI, Codex, Cursor, VS Code). Those client configs follow each tool's docs and were not run.
- Rewritten for first-time readers: each example output now has a guide to reading it (home page, README, quickstart, tutorials, gates reference); the gates diagram is grouped by the question each gate answers; glossary gained affected tests, golden test, scope, surface, UI target.
- `ritual verify --json` prints `{blocked, gates}` (the `state.json` gate records); MCP `ritual_verify` returns the same object as structured content next to the text.
- Not done: one whole real bundle in the hand-off tutorial (needs a paid run); "+4 tests" in that tutorial is unconfirmed.
- Note: `ritual init` does not write an AGENTS.md section (feat-008 note above is stale); it only reads AGENTS.md/CLAUDE.md into the context pack.

## 2026-12-18: Ritual works with more agents than Claude Code (issue #41, branch feat/41-multi-agent)
- The landscape changed in 2026: Gemini CLI was replaced by Antigravity CLI (`agy`, 18 June), and cursor.com's docs now redirect to Grok Build (`grok`). Targets: Claude Code, Codex, Antigravity and Cursor.
- `ritual run` and `task new --agent` start the agent set by `runner.kind`: `claude_code`, `codex` (`codex exec --json`, sandbox per stage, `--output-schema`) or `antigravity` (`agy -p --output-format json`, plan/accept-edits mode, `--settings` permissions, `--json-schema`). `Stage` no longer names Claude tools. Every stage gets the run time left and is killed when it runs out; `run_usd` binds only Claude Code (the others report tokens, not cost).
- `ritual init --agent claude|codex|antigravity|cursor` (or the new last question) writes the intake skill, the `ritual` MCP server and, except for Claude Code (plugin), the stop/session-start hooks in each agent's format. Existing files are merged, never duplicated.
- `ritual hook` reads Claude Code/Codex (`session_id`), Antigravity (`conversationId`) and Cursor (`conversation_id` + `workspace_roots`) events and answers each its own way (exit 2 + stderr; `{"decision":"continue"}`; `{"followup_message"}`).
- `ritual doctor` checks the configured agent's CLI. `GEMINI.md` joins AGENTS.md/CLAUDE.md in the context pack.
- Docs: one "Connect your agent" page (tabs per agent) replaces the Claude Code and "any agent" pages (redirects kept); ritual.yaml reference has a runner table of what each enforces.
- Verified only against each agent's docs and fake CLIs. One real `agy` call (quota exhausted) confirmed its error JSON and that `--settings` permissions parse. Codex is not installed here; no agent but Claude Code has been run end to end. Unverified: Codex `-c mcp_servers.*` override syntax, whether `codex exec -` counts as a prompt with `--output-schema`, Antigravity plan mode refusing edits, hooks firing in headless runs, Cursor hook timeout units (none set).
- Correction to the note above: `ritual init` does offer an AGENTS.md section, when AGENTS.md or CLAUDE.md exists.
