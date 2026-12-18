# Ritual — Architecture

Companion to `PRD.md`. Covers architecture, workflows, agent roles, component boundaries,
context management, skills/knowledge, validation, failure recovery, extensibility.

## 1. Guiding decisions

| Decision | Why | Rejected alternative |
|---|---|---|
| **Ritual is written in Dart** | `package:analyzer` gives exact AST, resolution and import graph; install via `dart pub global activate`; audience can contribute | TS/Python: would re-parse Dart badly or shell out for everything |
| **Orchestration is a deterministic state machine in code** | Loop counts, budgets, circuit breakers and gate order must not depend on an LLM following a prompt | A "skill" that tells the agent to loop until green (unbounded, unverifiable) |
| **We drive an existing agent CLI, not our own agent loop** | Tool use, file editing, permissions are solved; we add Dart judgment around them | Custom agent loop on a raw model API (large, generic, not our edge) |
| **Reuse `dart mcp-server`** (ships in the SDK: analyze, fix, format, run_tests, launch_app, hot_reload, widget_inspector, get_runtime_errors, flutter_driver, read_package_uris, pub_dev_search) | Maintained by the Dart team; version-matched to the SDK | Re-implementing DTD/VM-service clients |
| **Gates call the Dart CLI directly** (`dart analyze --format=machine`, `flutter test --reporter json`) | Machine-readable output, no MCP round-trip, reproducible | Going through MCP for gates |
| **Git worktree per task** | User's working tree untouched; diff = review surface; cheap rollback | Editing in place, stashing |

## 2. System overview

```
 Human ──► ritual init ──► ritual.yaml (versioned)        ┐ Phase 1
 Human ──► intake (skill in user's agent, or CLI) ──► contract.yaml (locked)  ┘

 ritual run <task>                                          Phase 2 (no human)
   ┌──────────── Orchestrator (state machine, budgets, breakers) ───────────┐
   │  worktree ─► Context Packer ─► PLAN (agent, fresh) ─► plan.json (validated)
   │                             ─► IMPLEMENT (agent, fresh) ─► edits
   │                             ─► GATES (code) ──fail──► Digest ─► REPAIR (agent, fresh) ─┐
   │                                    ▲──────────────────────────────────────────────────┘
   │                             ─► REVIEW (agent, fresh, read-only) ─► findings.json
   └─► Bundle Writer ─► .ritual/runs/<task>/<run>/bundle.md + artifacts/
                                                            Phase 3
 Human ──► reads bundle, diffs branch ritual/<task> ──► merge | ritual task revise
```

Process boundaries: `ritual` (Dart process) ↔ agent CLI subprocess (`claude -p`, `codex exec` or `agy -p`) ↔ MCP servers
the agent uses (`ritual mcp`, `dart mcp-server`) ↔ Dart/Flutter toolchain subprocesses.

## 3. Components

Repo layout (one Dart package):

```
bin/ritual.dart            CLI entry (package:args)
lib/src/toolchain/         resolve dart/flutter (FVM-aware), run processes, capture output
lib/src/detect/            pubspec/lockfile/.fvmrc/analysis_options/build.yaml → ProjectProfile
lib/src/config/            ritual.yaml schema, load, validate, write, diff
lib/src/index/             analyzer-based symbol index + import graph, incremental
lib/src/context/           context pack builder, token estimate, budget trimming
lib/src/contract/          contract schema + validation
lib/src/gates/             one file per gate + digest parsers
lib/src/orchestrator/      run state machine, budgets, fingerprints, worktree mgmt
lib/src/runner/            AgentRunner interface + Claude Code, Codex and Antigravity runners
lib/src/agents/            per-agent setup files for `ritual init --agent`
lib/src/bundle/            bundle.md + artifacts writer
lib/src/mcp/               `ritual mcp` stdio server (package:dart_mcp)
skills/                    shipped skills (markdown)
fixtures/                  small real Dart/Flutter projects used by tests
eval/                      benchmark repos + tasks + scorer
```

### 3.1 Toolchain
Resolves the SDK the project uses: `.fvmrc` → `fvm flutter`/`fvm dart`; else `flutter`/`dart`
on PATH. It checks the version against `environment:` and the lockfile and fails init on a
mismatch. Every subprocess call goes through one `run()` that records the command, exit code,
duration and output path, which become bundle evidence.

### 3.2 Detector → `ProjectProfile` (pure function of files on disk)
Implemented in `lib/src/detect/detect.dart` (feat-003). Frameworks and codegen builders are the
`Framework` / `CodegenBuilder` enums (each value carries the packages that signal it; declaration order
is precedence). The FVM pin is a toolchain fact, not a profile fact (`Toolchain.resolve`, which searches
parent folders like FVM does). `ritual doctor` checks the toolchain against **both** pubspec
`environment:` and pubspec.lock `sdks:`. Layer candidates arrive with `ritual init` (feat-007,
needs the import graph); theme primitives with the style gate (feat-012).
- Local packages: path dependencies and workspace members inside the project (name → folder).
- Kind: `flutter` dep + `lib/main.dart` → flutter_app; `flutter` + no main → flutter_package;
  `bin/` + `executables:` → dart_cli; `shelf`/`dart_frog`/`serverpod` deps → dart_server; `jaspr` dep →
  dart_web; else dart_package. Server/web framework detection is detailed in §3.11.
- Frameworks: from `pubspec.lock` (resolved versions, not constraints).
- Codegen: `build_runner` in dev deps + builders present (freezed, json_serializable,
  riverpod_generator, go_router_builder, mockito, drift, …) + `build.yaml`.
- Platforms (Flutter only): which of `android/ ios/ web/ macos/ windows/ linux/` exist. `ritual init`
  derives default sweep surfaces from them (no desktop/web folder → phone surfaces only).
- Traits (`ProjectTrait`, `lib/src/detect/traits.dart`, feat-026): project facts beyond kind and
  frameworks, each carrying the agent failure it prevents. `add_to_app` (`flutter: module:`),
  `flutterflow_export` (`lib/flutter_flow/flutter_flow_theme.dart`; its `lib/flutter_flow/**` is
  edit-blocked like generated code), `publishable` (a package with `version:` and no `publish_to: none`),
  `official_mvvm` (provider + `lib/ui/` + `lib/data/repositories/`, Flutter's recommended architecture),
  `flame_game`, `drift_database`, `legacy_dart2` / `pre_null_safety` (language version = SDK lower
  bound; `doctor` reports pre-null-safety as unsupported). A trait ships only with a named failure;
  its effects reach agents through existing seams (skills, gate settings, blocked globs, sweep
  surfaces), never as scaffolding. Who the *person* is (seniority, background) is not inferred from
  code: `ritual init` asks for review style instead. Rationale: `doc/research/` (archetype study).
- Tests: `test/` present, goldens (`matchesGoldenFile` usage), `flutter_test_config.dart`, `integration_test/`.
- Layers (candidates): top-level dirs under `lib/` and `lib/features/*/{data,domain,presentation}`
  patterns, plus the observed import directions between them.
- Design system (feat-027, §3.12): a known package (`FrameworkCategory.designSystem`: mix, forui,
  shadcn_ui, moon_design, fluent_ui, macos_ui) or in-house candidates (a workspace/path package or a
  `lib/` folder such as `design_system/`, `ui_kit/`, `app_ui/` that exports widgets and tokens), plus
  theme primitives: `ThemeData` construction sites, `ThemeExtension` subclasses, Mix token
  declarations, files named like tokens/colors/spacing. Material/Cupertino, now also the standalone
  `material_ui`/`cupertino_ui` packages, are the baseline, not a design system.

### 3.3 Config — `ritual.yaml` (committed)
Implemented in `lib/src/config/` (feat-005). **Decisions only**: anything Ritual can detect (SDK
versions, FVM pin, project kind, frameworks, codegen builders, goldens) is re-read by `detect()` on
every run, so a stored copy can never go stale. Every section is optional except `version`.
```yaml
version: 1
codegen: { command: null }        # override; null = derive from profile (build_runner build)
generated_globs: ["**/*.g.dart", "**/*.freezed.dart", "**/*.gr.dart", "**/*.mocks.dart"]  # + per-framework globs, §3.11
frameworks: { state: riverpod }   # overrides only, when detection is ambiguous
layers:
  - { name: presentation, paths: ["lib/features/*/presentation/**"], may_import: [domain, core] }
  - { name: domain,       paths: ["lib/features/*/domain/**"],       may_import: [core] }
  - { name: data,         paths: ["lib/features/*/data/**"],         may_import: [domain, core] }
  - { name: core,         paths: ["lib/core/**"],                    may_import: [] }
ui:
  theme_files: ["lib/core/theme/**"]
  design_system: { package: app_ui, components: ["packages/app_ui/lib/src/widgets/**"], tokens: ["packages/app_ui/lib/src/tokens/**"] }  # §3.12; null = baseline Material
  sweep: { surfaces: [{width: 360, height: 640, text_scale: 1.0}, {width: 360, height: 640, text_scale: 2.0}, {width: 1280, height: 800, text_scale: 1.0}] }
tests: { require_for_new_public_api: true }
budgets: { repair_rounds: 4, run_minutes: 45, run_usd: 5.0 }   # USD, matching the runner's --max-budget-usd
runner: { kind: claude_code, model: null }   # claude_code | codex | antigravity; null = runner default
```
Validation reports **every** problem with its exact path (`layers[1].may_import[0]: unknown layer
"domian"`): unknown keys (typos), wrong types, dangling `may_import`, duplicate layers, a framework
in the wrong category, unsupported versions. `writeConfig` refuses to replace an existing file;
`ritual init` shows `diffConfigs` (path-level changes) and asks first. Ritual writes the file with
every string double-quoted and stable key order.

### 3.4 Index — `.ritual/index.json` (gitignored)
- Built syntactically with `parseString` (package:analyzer), one file at a time: no resolution is
  needed for declarations and import edges, and it keeps each file independently re-parseable
  (2k files: 0.24 s cold, 0.11 s incremental, AOT). Per file: content hash (FNV-1a), project files it
  imports/exports/includes (`package:<own>/` → `lib/`, relative paths normalized), `part of` owner,
  public declarations `{name, kind, signature (header without body), doc1, file, line, superclass}`.
- Kinds: class, widget, mixin, extension, extension_type, enum, function, typedef, variable,
  provider. `widget` = class extending StatelessWidget/StatefulWidget/InheritedWidget/Consumer*/
  Hook* or, transitively, a project class that does. `provider` = top-level variable whose
  initializer starts with `…Provider` (incl. the code riverpod_generator emits for `@riverpod`).
- Declarations in generated parts (`generated_globs`) are attributed to their `part of` owner with
  no line; `importers`/`testsFor` of a part answer for its owner.
- Incremental: re-parse only files whose hash changed (syntactic entries don't depend on other
  files). The cache carries a format version, bumped whenever parser output changes.
- Queries: `find(name, kind)` (exact, then prefix, then substring), `similar(name, kind)` (camelCase
  words minus noise words app/my/custom/base, Jaccard ≥ 0.6: `PrimaryButton` ~ `AppPrimaryButton` ~
  `ButtonPrimary`), `importers(file)`, `testsFor(file)` (transitive importers under `test/`).
  CLI: `ritual index [dir]`, `ritual find <query> [--kind k] [--similar] [--project dir]`.
- `shortcut: JSON file loaded in memory, fine to ~10k files; move to sqlite if eval repos show load > 1 s.`

### 3.5 Contract — `.ritual/tasks/<id>/contract.yaml` (committed or not: user's choice)
```yaml
id: profile-avatar-upload
kind: feature            # feature | fix
goal: Users can change their avatar from the profile screen.
acceptance:
  - id: A1
    text: Tapping the avatar opens the image picker; on pick, the new avatar shows without restart.
    verify: widget_test   # widget_test | unit_test | probe | http_probe | review
  - id: A2
    text: Upload failure shows a SnackBar with a retry action.
    verify: widget_test
scope:
  allow: ["lib/features/profile/**", "test/features/profile/**"]
  deny_new_dependencies: true
ui_targets: [ProfileScreen, {new: AvatarPicker}]   # widgets the sweep must cover; {new: X} = created by the task
probes: []                            # dart_cli: [{run: "bin/x.dart --help", exit: 0, stdout_contains: "Usage"}]
http_probes: []                       # servers: [{criterion: A1, method: POST, path: /todos, json: {title: x}, expect: {status: 201, json_subset: {title: x}}}]; pages: expect: {status: 200, body_contains: "Hello"}
gates: default                        # or an explicit subset/extra list
budget: { repair_rounds: 4 }
notes: []                             # reviewer feedback appended by `ritual task revise`
```
Validation (code, `lib/src/contract/`, feat-013), every problem reported at its path
(`acceptance[1].verify: …`). Shape (`parseContract`): id is lowercase-hyphenated; kind, goal,
≥ 1 criterion, each with a unique id, text and a known `verify`; `scope.allow` non-empty (an empty scope
allows nothing); known gate names. Against the project (`checkContract`): `review`-only criteria ≤ 1/3;
a `probe`/`http_probe` criterion needs a probe entry naming it; `widget_test` needs Flutter and
`http_probe` a server; probes may only name existing criteria; each scope glob's folder (the part before
its first wildcard) exists; `ui_targets` are widgets in the index unless `{new: X}`, and only in Flutter
projects. `TaskScope` (allow, deny_new_dependencies) is the type G0 enforces.

Commands: `ritual task new <id> "<goal>" [--kind fix]` writes a draft (no criteria, no scope, so
`check` fails until they are added; `--agent` launches the intake agent instead, feat-019);
`ritual task check <id>` (exit 0 valid, 65 invalid, 66 missing); `ritual task revise <id> "<feedback>"`
appends a note and re-checks (starting a new cycle is `ritual run`, feat-015).

### 3.6 Context packer
Builds a deterministic, budgeted markdown pack per stage. Priority order (trim from the bottom):
1. Contract (always whole).
2. Rules: `ritual.yaml` conventions rendered as ≤ 30 lines + the project's own AGENTS.md/CLAUDE.md/GEMINI.md if present.
3. Skills selected by profile + contract (see §6).
4. Full text of in-scope files most related to the goal (path match on contract nouns + index hits).
5. Signatures (not bodies) of symbols referenced by those files, 1 hop, resolved by the analyzer.
6. Reuse candidates: `similar()` hits for nouns in the goal/criteria, as signatures + file paths.
7. For repair: the failure digest replaces 4–6 partially (failing files whole, rest as signatures).

Implemented in `lib/src/context/context_pack.dart` (feat-008); `ritual context "<goal>"` prints it.
Goal words (lowercased, ≥ 3 letters, stop words dropped, plural `s` stripped) rank non-generated
files by shared words in their path and symbol names; the top 8 go in whole, symbols of the rest
become reuse candidates (≤ 15). Signatures (item 5) come from the index's 1-hop dependencies, not
analyzer resolution: the index already holds every public signature. Items 1 and 7 use the free-text
goal until contracts (feat-013) and failure digests (feat-009+) exist; item 3 waits for skills
(feat-018). Trimming drops whole blocks from the end; the goal is never dropped.

Generated files never appear; their owner's declarations do. Token estimate = chars/4
`shortcut: heuristic, replace with the runner's count endpoint if eval shows >15% budget error`.

### 3.7 Agent runner
```dart
abstract interface class AgentRunner {
  Future<StageResult> run(StageRequest req); // prompt, contextPack, cwd, allowedTools, mcpServers, outputSchema?, budget
}
```
MVP implementation `ClaudeCodeRunner` (flags verified in spike S3): `claude -p --output-format json`
with `--json-schema` for plan/review (result in `structured_output`), `--append-system-prompt` (stage
role), `--mcp-config` + `--strict-mcp-config` (ritual + dart servers only), `--setting-sources project`
(keeps the user's own hooks out of stages), `--allowedTools`/`--disallowedTools` (per stage, below),
`--max-budget-usd` (per-stage cap from the contract budget), `--no-session-persistence`, cwd = worktree.
It records `usage` and `total_cost_usd` per stage.
Other runners (issue #41), chosen by `runner.kind`: `CodexRunner` runs `codex exec --json
--ephemeral --sandbox read-only|workspace-write -c approval_policy="never"` with the role as
`developer_instructions`, MCP servers as `-c mcp_servers.*` overrides, `--output-schema` for
plan/review, and reads the answer from the last `agent_message` event; `AntigravityRunner` runs
`agy -p --output-format json --mode plan|accept-edits --settings {permissions}` with
`--json-schema`, the role leading the prompt, and MCP servers from `.agents/mcp_config.json`.
Neither reports cost, so `run_usd` only binds Claude Code; every runner gets the run time left
(`StageRequest.timeLimit`) and is killed when it runs out. Claude tool names live in
`ClaudeCodeRunner`; `Stage` carries only `readOnly`.
Built (feat-014, `lib/src/runner/`): the prompt goes in on **stdin** (packs never hit argument
limits); tool boundaries are per `Stage` (plan/review: `Read,Glob,Grep,mcp__ritual,mcp__dart`, with
`Edit,Write,NotebookEdit,Bash` denied; implement/repair add `Edit,Write,Bash(dart:*),Bash(flutter:*)`;
every stage denies `Task,WebFetch,WebSearch,Bash(git:*)`). Outcomes map from the result `subtype`:
`success` → completed, `error_max_budget_usd` → budget_exceeded (observed: `is_error: true`,
`terminal_reason: budget_exhausted`, exit 0), `error_max_turns` → max_turns, anything else or
non-JSON output → failed with stderr. Usage is summed from `modelUsage` (the top-level `usage` is
zero when the cap trips and omits small-model calls). `FakeRunner` plays scripted steps (file
edits + answers) and throws when the script runs out. `Plan`/`planSchema`/`parsePlan` check the
planner's answer structurally; `eval/runner_plans.dart` is the paid acceptance run.
The interface exists because the runner is an external process we must swap (PRD P2 runners)
and fake in tests. It is the one deliberate seam.

### 3.8 Gates (code; fixed order; each returns `pass | fail(digest) | warn(note) | skip(reason)`)

| # | Gate | Runs when | Blocking | Mechanism |
|---|---|---|---|---|
| G0 | **guard** | always | yes | No hand edits to generated files (a generated file may change only with its source `a.dart` ← `a.g.dart`, or with `build.yaml`), nothing outside `scope.allow`; when deps are denied, no new pubspec dependency and no `pubspec.lock` change. `git diff --name-status` + untracked files vs globs |
| G1 | **codegen** | diff touches a non-generated Dart file with a `part`/`import` directive to a generated file (per `generated_globs`), or `build.yaml`; skipped when the project has no codegen | yes | `codegen.command`, else `dart run build_runner build` when the profile uses codegen (build_runner 2.x dropped `--delete-conflicting-outputs`); digest = the `E <builder> on <file>:` error blocks (1.x: `[SEVERE]`), else the output tail. Builders that scan annotations project-wide (injectable) aren't triggered yet |
| G2 | **format** | always | no (auto-fixed) | `dart format` on changed files |
| G3 | **fix** | always | no (auto-fixed) | `dart fix --apply <file>` once per changed file (the tool takes one path) |
| G4 | **analyze** | always | yes | `dart analyze --format=machine`; errors + warnings fail; `deprecated_member_use*` on **changed lines** fail; pre-existing diagnostics are baselined at worktree creation as a multiset of `(file, code, message)` and cancelled out (S4: 10/10 vs 6/10 for line matching) |
| G5 | **layers** | `layers` configured | yes | Import graph of changed files vs `may_import` (every import of a changed file is judged, so a pre-existing violation in a touched file fails too); code `imports_<layer>` |
| G6 | **tests** | always | yes | Affected tests first (`testsFor` changed files + new tests), then full suite once affected tests pass. `--reporter json`; each failing test (≤ 5) rerun once by `--plain-name`: passing on rerun = flaky → `warn`, not fail, and a flake seen in the affected run stays reported after the full suite |
| G7 | **coverage-of-contract** | always | yes | Each `widget_test`/`unit_test` criterion maps to ≥ 1 test whose own name starts with the criterion id (`A1: …`, after any group names), in a test file the change touched (so an earlier task's `A1` can't prove this one), and every such test passed in G6 (a flaky one doesn't count); reads G6's outcomes through a shared `TestReport` |
| G8 | **ui-sweep** (Flutter) | `ui_targets` non-empty | yes | Re-runs the `widget_test` criterion tests (found in G6's outcomes) and the tests covering existing UI targets under every `sweep` size × text scale, with Roboto/MaterialIcons and pubspec fonts loaded; fails on overflow and any test failure; after each widget test's body, evaluates `androidTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline` through a binding subclass (`runTest` wraps the body; the guidelines get a stand-in tester that only exposes the binding). Codes `overflow`, `accessibility`, `test_failed` |
| G9 | **probes** | `probes` / `http_probes` non-empty | yes | CLI: `sh -c <run>` in the project, assert exit code / stdout. Server: start it (§3.11), wait for the port, send each request (`json` = request body), assert status + `json_subset` + `body_contains` (rendered HTML), fail on `Error thrown by handler`/`Unhandled exception`/`Uncaught` in the server log, stop it; the last 40 log lines go into the digest. Codes `wrong_exit`, `stdout_missing`, `server_not_started`, `wrong_status`, `json_mismatch`, `server_error`. Each probe is criterion evidence (checked by `ritual task check`, not G7) |
| G10 | **reuse** | new public declarations | no (warn → one repair round) | Declarations (class, widget, function, mixin, extension) in changed `lib/` files that the file at the base ref lacks; each listed with ≤ 3 `similar()` matches from the current index (other new names excluded), design-system components first, plus "X (design system; already wraps Y)" when the new widget builds what a component wraps |
| G11 | **style** (Flutter) | new code outside theme/design-system files | no (warn) | AST checks against the project's design system (§3.12): hard-coded `Color(0x…)`/`Colors.*`, literal `TextStyle(fontSize:)`/`EdgeInsets` values where tokens exist (Mix: literals inside stylers instead of `ColorToken`/`SpaceToken` refs); a raw widget the design system wraps (`FilledButton` when `AppButton` builds one). Built: `Color(…)`, `Colors.*`, literal `TextStyle(fontSize:)` and wrapped widgets, on **added lines** of changed `lib/` files, outside `ui.theme_files` and the design system's component/token globs; advice names a Mix token (`brandPrimary()`), the in-house tokens, or `Theme.of(context)`. Not yet: `EdgeInsets` literals, `const` constructors. Skips non-Flutter projects |
| G12 | **live** (Flutter, P1) | `ui_targets` non-empty, project has `macos/`, host is macOS | yes | `flutter build macos --debug` first (`launch_app` gives up after 90 s), then `dart mcp-server` `launch_app`, wait 5 s, `get_runtime_errors`, `_flutter.screenshot` via `vm_service`, `stop_app`. Any runtime error fails; the screenshot is copied into the bundle as `live.png` |

`ritual verify [--base <ref>] [--task <id>] [--json]` (feat-012) runs G0–G12 on the working tree against `--base` (default `HEAD`), prints the gate table then each non-pass detail (with `--json`: `{blocked, gates: [{gate, verdict, ms, detail?}]}`, the gate records of `state.json`), and exits 1 when a blocking gate failed. The G4 baseline comes from analyzing the base in a temporary `git worktree` (removed afterwards). With `--task`, the contract supplies the scope (G0), the criteria (G7), and its `gates` list narrows which gates run. Ritual's own `.ritual/` folder is never part of the change.

Runner rules (feat-009): after a blocking gate fails, every later gate is `skip`. G2/G3 detect what they rewrote by comparing file contents before and after (not by parsing the tool's summary) and `warn` with the file list. Generated files are never formatted or fixed.

The G7 naming convention is how Ritual links criteria to evidence without an LLM.
G8 mechanism (proven in spike S1, built in feat-021): Ritual generates `test/ritual_sweep_test.dart` in the project for one run and deletes it. It
imports the selected test files and reruns each `main()` in one group per surface (view size,
devicePixelRatio 1, text scale), loads real fonts (Roboto + MaterialIcons from `$FLUTTER_ROOT`, plus the
project's pubspec fonts) and swaps the golden comparator for a capturing one. The project's own
`flutter_test_config.dart` still applies, since Flutter uses the nearest config. Real fonts matter:
Ahem over-reports overflow.

Digest format (what repair sees), capped at ~2k tokens:
```
GATE analyze FAILED (3 diagnostics, 2 files)
lib/features/profile/presentation/avatar.dart:42:7 error undefined_method 'pickImage' isn't defined for 'ImagePicker'
  40 |   final picker = ImagePicker();
  41 |   final file = await
> 42 |       picker.pickImage(source: ImageSource.gallery);
hint: package image_picker 1.1.2 (pubspec.lock). API source: read_package_uris package:image_picker/image_picker.dart
```
(The `hint:` line for package APIs is not built yet; it comes with the repair loop.)
Failure **fingerprint** = sorted set of `(gate, file, code|test-name)`. Used for no-progress detection.

### 3.9 Bundle — `.ritual/runs/<task>/<run-n>/`
`bundle.md`: status (green / blocked / aborted) · goal · criteria → evidence table (test name,
gate, result, artifact link) · diff stat + branch name · gate log table (command, exit, duration) ·
warnings (reuse, style, scope near-misses) · UI images (sweep screenshots when the test captured
them; live screenshots in P1) · decision log (from plan/implement/review structured outputs) ·
cost (tokens/stage, wall-clock) · for blocked: last fingerprint, attempts, what each repair tried.

As built (feat-017, `lib/src/run/bundle.dart`): written when a run stops (green, blocked or aborted,
not when the runner crashes, which leaves the run resumable). Artifacts next to `bundle.md` are
`diff.patch`, `plan.json`, `findings.json` and `stages.json`. A resume keeps the run's number; a new run takes
one past the highest. The run state keeps the last gate round and the criterion-named tests, so a resumed
run's bundle is complete. Differences from the list above:
- The gate log shows gate, verdict and duration, not each command's exit code.
- "What each repair tried" is the first line of the repair agent's final message.
- UI images are left out until a gate captures them; G8 replaces the golden comparator and saves none.
- The review-style init question stays open: nothing in the docs yet says what it would change in the bundle.

### 3.10 MCP server — `ritual mcp`
Tools: `ritual_find`, `ritual_similar`, `ritual_context` (pack for a free-text goal),
`ritual_conventions`, `ritual_dependents` (importers + covering tests of a file) — implemented in
`lib/src/mcp/server.dart` on the Dart team's `dart_mcp` package (feat-008); each call refreshes the
index incrementally first. `ritual_contract_check` (contract YAML text → every problem, or `valid`) is served since feat-013;
`ritual_verify` (optional `base`, `task_id`: the `ritual verify` table and digests as text, and the `--json` object as structured content) since feat-012. These serve both the stage agents and humans working interactively in any
MCP client. Ritual's deterministic value is then available without the autonomous loop.

### 3.11 Server and web frameworks

Same pipeline, same gates; what differs per framework is detection, codegen, generated files,
how the thing is started for G9, and which skill loads. All of it is data in one table in
`lib/src/detect/`, not a plugin.

| | **Shelf** (MVP) | **Dart Frog** (MVP) | **Serverpod** (P1) | **Jaspr** (P1) |
|---|---|---|---|---|
| Detect | `shelf` in lockfile + `bin/*.dart` calling `serve` | `dart_frog` dep + `routes/` dir | `serverpod` dep + `config/generator.yaml`; sibling `*_client` / `*_flutter` packages | `jaspr` dep (+ `jaspr` section in pubspec: mode static/server/client) |
| Codegen (G1) | none, or build_runner if used | route graph is generated by `dart_frog build`/`dev`; run `dart_frog build` when files under `routes/` are added/removed/renamed | `serverpod generate` when `*.spy.yaml` models or endpoint signatures change; **not** build_runner | build_runner with `jaspr_builder` (`@client`, `@Import`) |
| Generated globs (index/context excluded, G0 edit-blocked) | — | `.dart_frog/**`, `build/**` | `lib/src/generated/**` (server), `*_client/lib/src/protocol/**` | standard `*.g.dart` + `web/*.dart.js` |
| Start for G9 | `dart run <entry>` with `PORT` env | `dart build/bin/server.dart` after `dart_frog build` (no hot-reload dev server in gates) | `docker compose up -d` → `dart bin/main.dart --apply-migrations` | `jaspr build` then serve output, or `jaspr serve` for server mode |
| G9 evidence | HTTP status/JSON, server log | same | same + migration applied cleanly | rendered HTML contains / not contains, status |
| Tests (G6) | `dart test`, `shelf` handler unit tests | `dart test` with mocked `RequestContext` (project's own pattern) | `serverpod_test` `withServerpod` (needs DB up) | `jaspr_test` component tests |
| Extra gate | — | — | **migration check**: model with `table:` changed ⇒ a new migration exists (`serverpod create-migration` output in diff) | — |
| Skill | `shelf` (Pipeline, middleware, Router, error handling) | `dart-frog` (file routes, `[id].dart` params, `_middleware.dart`, `context.read` DI) | `serverpod` (endpoints, models, sessions, migrations, auth module) | `jaspr` (components, SSR vs client, `@client` boundaries) |

Why Serverpod and Jaspr are P1, not MVP:
- **Serverpod** tasks change three packages at once (model + endpoint in server, generated client, Flutter
  call site), require Docker-backed Postgres/Redis to run tests and probes, and add migrations. That needs
  multi-member task scope (MVP is one member per task) and an infra lifecycle (start/health-check/teardown
  of containers) in the gate runner. Both are P1 work items, not tweaks.
- **Jaspr** needs page-level evidence; rendered-HTML probes cover SSR, but client hydration needs a
  browser check. P1 starts with HTML probes only.

Built (feat-023): Shelf start = `dart run bin/server.dart` (else the first `bin/*.dart` calling `serve(`); Dart Frog = `dart_frog build` then `dart build/bin/server.dart`; G1 runs `dart_frog build` when a `routes/` file is added or deleted; init proposes `.dart_frog/**` and `build/**` as generated. A codegen tool that can't start fails G1 with its name.

Built (feat-025): Jaspr server mode only. G9 runs `dart run lib/main.server.dart` (else the first `lib/*.dart` calling `Jaspr.initializeApp(`), so `jaspr_cli` is not needed; static and client modes are not served.

Built (feat-024, partial): G1 runs `serverpod generate` on `*.spy.yaml` or `*_endpoint.dart` changes and fails when a table model changes without a new migration. G9 runs `docker compose up --detach --wait`, starts `dart bin/main.dart --apply-migrations` with `SERVERPOD_API_SERVER_PORT`, and runs `down` (volumes kept) only if it started the services. G6 runs inside the same compose lifecycle. A task in a Serverpod server covers the sibling `*_client` and `*_flutter` packages: their files appear as `../name/…` in the diff and the scope globs, and G4, the commit and the diff include them. G6 also runs the sibling packages' test suites, and the index holds their `lib/` symbols. Not yet: a fixture with real Serverpod.

Server lifecycle in G9 (shared by all frameworks): pick a free port → start the process with `PORT` set
→ poll a health path or the first probe path until it answers (timeout 60 s) → run probes → SIGTERM,
then SIGKILL after 5 s → server stdout/stderr saved as bundle artifacts. Uncaught exceptions in the
log during probes fail the gate even if the HTTP status matched.

### 3.12 Design systems (feat-027)
Teams rarely build UI from raw Material: they have an in-house component package, a token layer, or a
third-party system (Mix, forui, shadcn_ui, …). An agent that ignores it produces code that compiles,
passes tests and still gets rejected in review. Ritual treats the design system as a project fact:
- **Detection** (§3.2): known packages from the lockfile; in-house candidates proposed by `ritual init`
  and confirmed in its one question batch, then stored as `ui.design_system` (components and tokens
  globs). `widgetbook` use-cases, when present, point at the component catalog.
- **Index**: packages inside the project (path dependencies and workspace members, profile
  `local_packages`) are indexed as project code, and their `package:` imports resolve to project files,
  so `testsFor`/`importers` cross into them. Each class records the widget its `build` returns
  (`builds`), and top-level `XxxToken(...)` constants are `token` symbols (index format 2).
  `DesignCatalog` (`lib/src/design/design_system.dart`) reads components (widgets under the component
  globs), tokens (`token` symbols and `ThemeExtension` classes under the token globs) and the *wrap map*
  (`FilledButton` → `AppButton`) from the index at query time, so code decides "use `AppButton`
  instead of `FilledButton`", not an LLM.
- **Init proposal**: an in-house candidate (a local package or `lib/` folder named like `app_ui`,
  `ui_kit`, `design_system`, `*_ui` that holds widgets) wins over a known package, since it usually
  wraps one; a known package alone gives `package` + the project's token files. One yes/no question.
- **Context pack and MCP**: the rules block (and `ritual_conventions`) names the design system, its
  components with what they wrap, "use X, not Y" lines, and its tokens. Ranking reuse candidates from
  the design system first arrives with G10 (feat-012).
- **Gates**: G10 ranks design-system components first; G11 checks literals against tokens and raw
  widgets against the wrap map. Design-system files themselves are exempt (that is where literals live).
- **Skills**: `flutter-ui-judgment` says "use the project's design system first". Systems whose API
  agents routinely get wrong get their own version-ranged skill (`mix-2`: Mix 2.x replaced the 1.x
  attribute API with stylers → specs and typed `MixToken`s), P1, shipped only with a named failure.
- **Sweep (G8)**: unchanged; the rerun tests already wrap widgets in the system's scope
  (`MixScope`, `FTheme`, the app theme).

## 4. Workflows

### 4.1 `ritual init` (human present)
Implemented in `lib/src/commands/init.dart` + `lib/src/init/proposal.dart` (feat-007).
detect → build index → propose (pure, `propose(profile, index)`) → print profile, layers and any
existing imports that already break them → one batch of questions → write `ritual.yaml` → add
`.ritual/` runtime paths (`index.json`, `runs/`, `wt/`) to `.gitignore` unless already covered.
- Layers: proposed only for the feature-first layout (`lib/features/*/{presentation,domain,data}`
  + `lib/core`), with clean-architecture `may_import` rules (`CleanLayer` enum) limited to layers
  present. Other layouts get no layers; the user adds rules by hand.
- Questions: enforce the layers? require tests for new public API? and, when several state
  libraries are present, which one new code uses (→ `frameworks.state`). Empty answer or end of
  input = default, so `ritual init < /dev/null` is non-interactive.
- Defaults from detection: sweep surfaces drop the desktop size when only `android/`/`ios/` exist;
  trait `protectedGlobs` (FlutterFlow's `lib/flutter_flow/**`) join `generated_globs`.
- Rerun: shows `diffConfigs` against the existing file and replaces it only on an explicit yes.
- Not in init (moved): the baseline smoke run (the run's PREPARE step baselines diagnostics and
  tests per run, §4.3, so an init-time baseline would go stale); the AGENTS.md/CLAUDE.md section
  now lands at the end of init (feat-008): offered only when one of those files exists, default
  no, never added twice; the review-style question (with the bundle,
  feat-017, its only consumer).

### 4.2 Intake → locked contract (human present)
Two entry points, same output:
- **In the user's agent** (primary): the `ritual-intake` skill tells the agent to call
  `ritual_context` for the goal, draft a contract, ask the user one batch of edge-case questions,
  then `ritual_contract_check` until valid, then write it.
- **CLI**: `ritual task new "<goal>"` launches the runner interactively with the same skill.
Locking = contract file written + `ritual task check` green. After that the human is out.

As built (feat-019):
- **The skill.** It ships as a Claude Code skill at `lib/agent_skills/ritual-intake/SKILL.md`, kept
  apart from the stage skills in `lib/skills`. Its steps: name the task, read the project with
  `ritual_context`, `ritual_conventions` and `ritual_find`, draft the contract, ask one numbered batch
  of at most five questions with a proposed answer each, check with `ritual_contract_check` until
  valid, then write it.
- **Init.** `ritual init` asks which agent to set up (default `claude`; `--agent` skips the
  question): the skill goes to `.claude/skills/` (Claude Code) or `.agents/skills/` (Codex,
  Antigravity, Cursor), `ritual mcp` to the agent's MCP config, and, except for Claude Code (whose
  hooks come from the plugin), `ritual hook` entries to its hooks file. Existing entries and an
  edited skill are kept; an unreadable file is left alone. (Issue #41.)
- **CLI.** `ritual task new <id> "<goal>" --agent` starts the `runner.kind` agent in the terminal
  with the skill as instructions (Claude: `--append-system-prompt`; Codex: `developer_instructions`;
  Antigravity: the first message) and Ritual's MCP tools. Writing the contract still asks the
  human. When the agent exits, the command runs `task check`: exit 0 valid, 65 invalid, 66 missing,
  69 when the agent can't start.
- **Acceptance run** (headless, on `dart_pkg`, $1.03). The agent used `ritual_context`,
  `ritual_conventions`, `ritual_find` and `ritual_contract_check`, asked five questions, and after
  "ok" its contract passed `ritual task check`.

### 4.3 `ritual run <task>` (no human)
```
PREPARE   clean-state check on base ref → persistent worktree .ritual/wt (S2): check out
          ritual/<task> from base, drop untracked files except .dart_tool (fallback: fresh worktree)
          → pub get (offline first) → baseline analyze diagnostics + index snapshot
PLAN      fresh session, read-only tools. Output plan.json:
          {steps[], files_to_change[], files_to_create[], reuse[{symbol,file}], tests[{criterion,file,name}], risks[]}
          Code validates: files within scope, reuse symbols exist, every criterion has a test.
          Invalid → one re-plan with the validation errors → still invalid → blocked.
IMPLEMENT fresh session, edit tools + ritual/dart MCP. Prompt = pack + plan.json.
          Agent may call ritual_verify itself (cheap inner loop); not trusted as final.
GATES     G0..G12 in order; first blocking failure → digest.
REPAIR    fresh session: contract + plan + current diff + digest + pack(failing files).
          → GATES. Loop until green or a breaker trips.
REVIEW    fresh, read-only session: contract + diff + gate results + UI images.
          Output findings.json [{criterion|null, severity: blocking|note, file, line, text}].
          Blocking findings → one REPAIR round → GATES → no second review (avoid loops).
FINISH    single commit on ritual/<task> ("ritual: <goal>" + criteria ids) → bundle → print path.
```
Breakers (any → status `blocked`, worktree kept, bundle written):
repair rounds > budget · same fingerprint twice in a row · fingerprint set growing for two rounds ·
wall-clock or token budget exceeded · agent edits a denied path twice · runner crash twice.

As built (feat-015, `lib/src/run/`):
- State goes to `.ritual/runs/<task>/state.json` after every step; `ritual run <task> --resume` continues from
  the last saved step in the same worktree, and the wall clock restarts.
- The budget is USD (`budgets.run_usd`, read from the main checkout's config). Each stage gets what is left of it.
- Repair rounds are `budget.repair_rounds` from the contract, else the one in config.
- A denied-path edit fails G0, so a repeat trips the same-fingerprint breaker; there is no separate counter.
  When gates fail without structured failures, the digest itself is the fingerprint.
- Ctrl-C stops before the next step with status `aborted` (exit 130); blocked exits 1, green exits 0.
- REVIEW (feat-016, `lib/src/runner/review.dart`) runs once, on the first green gates. Its prompt carries
  the contract, plan, gate table and diff. Findings are kept in the run state for the bundle. Blocking ones
  become the repair digest, and after that round the gates alone decide. An answer outside the findings
  schema counts as a failed stage: retried once, then blocked.
- FINISH commits, then the bundle (§3.9) is written and its path printed with the branch, worktree and cost.

### 4.4 Review & revise (human present)
Human reads `bundle.md`, inspects branch. Merge is the human's git action. `ritual task revise
<id> "<feedback>"` appends feedback as a new criterion or note and runs again from the branch head.

## 5. Agent roles and boundaries

| Role | LLM? | Context in | Tools | Output (validated) | Must not |
|---|---|---|---|---|---|
| Intake | yes, in user's session | goal, `ritual_context` | ritual MCP read tools | contract.yaml | write code |
| Planner | yes, fresh | pack | read files, ritual_find/similar, dart `read_package_uris` | plan.json | edit files |
| Implementer | yes, fresh | pack + plan | edit/write within worktree, ritual_verify, dart analyze/run_tests, `Bash(dart:*)`, `Bash(flutter:*)` | edits | touch generated files, add deps unless allowed, git ops |
| Repairer | same prompt family as implementer, fresh | digest + diff + reduced pack | same as implementer | edits | widen scope to "fix" unrelated code |
| Reviewer | yes, fresh | contract + diff + evidence | read-only | findings.json | edit |
| Orchestrator, gates, packer, index, bundle | **no** | — | — | — | — |

Single-level only: stage agents may not spawn sub-agents (`Task` tool disabled). Four LLM roles
total. The reviewer stays only if evals show it catches defects gates miss (see PLAN §Testing).
Otherwise it is cut.

## 6. Skills and knowledge strategy

Three tiers, cheapest first. Knowledge moves up a tier only when the lower tier can't express it.

1. **Derived from the project (code, always on):** index, conventions in `ritual.yaml`,
   existing analyzer lints, resolved package versions. Ground truth; costs no prompt prose.
2. **Enforced by gates (code):** anything checkable (codegen, deprecations, layers, overflow,
   a11y, hard-coded styles, scope). If a rule can be a gate it is not written as a skill.
3. **Skills (prose, loaded on demand):** judgment that code can't check: widget decomposition,
   state-management idioms, UI design taste, testing patterns.

Skill file format: `lib/skills/<name>.md` (under `lib/` so `package:ritual_cli/skills/` resolves
wherever Ritual is installed) with front matter:
```yaml
name: riverpod-3
applies_when: { dependency: flutter_riverpod, version: ">=3.0.0 <4.0.0" }
stages: [plan, implement, repair]
prevents: "Mixing legacy StateNotifier with Notifier; ref.read in build; missing autoDispose for screen-scoped state"
max_tokens: 1500
```
`applies_when` is `{dependency, version?}` (a resolved direct dependency, optionally in a
pub_semver range), `{flutter: true}`, or absent (always). The body must fit `max_tokens`
(chars / 4, the packer's estimate). Selection (`selectSkills`, feat-018) filters by stage and
`applies_when`, sorted by name.
`prevents` is mandatory: a skill with no named failure doesn't ship. Each skill has ≥ 1 eval task
that fails more often without it. Project overrides: `.ritual/skills/*.md` (same format) win over shipped ones.

MVP skill set: `dart-idioms` (records, patterns, sealed classes, null safety, no needless
classes) · `flutter-widgets` (composition, const, keys, build purity, splitting widgets vs helper
methods) · `flutter-ui-judgment` (use existing theme/tokens, spacing scale, responsive with
LayoutBuilder/MediaQuery.sizeOf, adaptive components, empty/loading/error states) · `flutter-testing`
(pumping, finders, fakes over mocks, criterion-named tests, sweep snippet) · `codegen` (freezed/
json_serializable conventions, never edit generated, when build runs) · `riverpod-3` · `bloc-9` ·
`go-router` · `shelf` · `dart-frog` (10 in MVP; `serverpod`, `jaspr` and design-system skills such as `mix-2` in P1, §3.12). **[R]** Research should confirm the top state/routing libraries. Versions in
skill names are placeholders until the research confirms which versions dominate.

Dependency API knowledge: not shipped as prose. Agents read the **resolved** source through
`read_package_uris`, and G4 catches whatever they still get wrong. A generated "dependency
signature digest" is a later option, built only if evals show API-misuse failures that survive repair.

## 7. Validation and feedback loops

- Inner loop (agent-driven, cheap): implementer calls `ritual_verify` / dart analyze while working.
- Outer loop (orchestrator-driven, authoritative): full gate sequence after each implement/repair.
- Only the outer loop's results go in the bundle. "Done" is never the agent's claim.
- Baselines: pre-existing analyzer diagnostics and failing tests are recorded at PREPARE and
  excluded, so Ritual neither fixes unrelated debt nor blames the agent for it. The bundle lists
  them separately.

## 8. Failure recovery

| Failure | Response |
|---|---|
| Gate fails | Digest → repair (bounded) |
| Same failure twice | Stop: `blocked`, bundle explains |
| Flaky test (fails then passes on rerun) | Pass with warning in bundle |
| build_runner conflict / crash | Retry once after deleting the conflicting generated outputs (the flag is gone in build_runner 2.17) → else blocked |
| Runner crash / timeout | Retry stage once, then blocked |
| Plan invalid twice | blocked (usually contract too vague; bundle says which criterion) |
| Ctrl-C | `aborted`, worktree kept, bundle written |
| Resume | `ritual run <task> --resume` continues from the last completed stage using `.ritual/runs/<task>/state.json` |

## 9. Core vs skill vs external

| Concern | Where |
|---|---|
| Detection, config, index, packing, contract validation, orchestration, gates, bundle | **Core (Dart code)** |
| Widget/UI/state-mgmt/testing judgment | **Skills** |
| Analyzer, formatter, fixes, tests, codegen, DTD/VM service, live app control, pub.dev search | **External** (Dart SDK, `dart mcp-server`, build_runner) |
| Editing files, tool-use loop, model access | **External** (agent CLI) |
| Merging, pushing, PRs | **Human** (or their existing tools) |

## 10. Extensibility (only these seams)

1. `AgentRunner`: add Codex/Gemini/OpenCode runners after MVP.
2. Gates: internal list keyed by name; a `ritual.yaml` `gates.custom: [{name, run, blocking}]`
   entry runs any shell command as a gate (covers custom_lint, DCM, melos scripts) without plugins.
3. Skills: project-level overrides directory.
4. Framework adapters are **not** a plugin system; they are `ProjectProfile.kind` branches in
   gate selection (sweep for Flutter, probes for CLI, HTTP probes for servers, §3.11).
