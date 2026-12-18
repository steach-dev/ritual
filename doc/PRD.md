# Ritual — Product Requirements

Status: draft v1 (2026-12-11). Evidence base: the Ritual project brief. Research-agent findings
have **not** been received yet; claims marked **[R]** are assumptions they should confirm or kill.

## 1. Vision and positioning

**Ritual makes an AI agent's Dart/Flutter output arrive verified.** The human states intent at the
start and reviews evidence at the end; in between, Ritual runs the agent inside deterministic,
Dart-native gates until the work is green or a circuit breaker stops it.

Ritual is **not** an editor, **not** a new coding agent, and **not** a model. It is a harness:
a Dart CLI and MCP server that (a) understands a Dart project deterministically, (b) packs the
right context, (c) drives an existing agent (Claude Code first) through isolated stages, and
(d) proves the result with Dart's own toolchain.

Positioning in one line: *generic agents know code; Ritual knows your pubspec, your codegen, your
layers, your widgets, and refuses to call work done until Dart says it is.*

Bookend autonomy: **human at the beginning and end, never in the middle.**

## 2. Target users

| User | Context | What they want from Ritual |
|---|---|---|
| **P1 — Flutter product engineer** (primary) | Existing app, 20k–300k LOC, Riverpod/Bloc, freezed/json_serializable, go_router | Hand off a scoped feature or bug and get back a reviewable, green branch instead of babysitting a chat |
| **P2 — Dart package / CLI author** | Pure Dart, strong test culture | Same loop with tests + command probes as proof |
| **P3 — Dart backend dev** | Shelf, Dart Frog (MVP); Serverpod (P1) | Endpoint-level runtime evidence: real HTTP requests against the running server |
| **P5 — Dart web dev** (P1) | Jaspr | Rendered-page evidence for SSR/client components |
| **P4 — Tech lead** | Owns conventions | Conventions and layer rules enforced on agent output, not just described |

Not targeted: people who don't write Dart; beginners who want an app generated from a prompt.

## 3. Problems (from the brief), each with Ritual's answer and a metric

| # | Problem | Ritual response | Metric |
|---|---|---|---|
| P-1 | **Human-as-compiler loop**: dev relays analyzer/test errors back to the agent | Gates run automatically; failures are digested and fed back to a fresh repair stage | Human interventions per task (target 0 between contract and review) |
| P-2 | **Codegen friction**: forgotten `build_runner`, edits to generated files, `.g.dart` noise in context | Codegen gate triggers on annotation/part changes; generated files excluded from context and edit-blocked | Tasks failing for stale codegen; tokens spent on generated files (target 0) |
| P-3 | **Deprecated / wrong-version APIs** | Analyzer pinned to the project's SDK via FVM/lockfile; `deprecated_member_use` treated as failure for new code; `dart fix --apply`; version-true package source via `read_package_uris` | New deprecation diagnostics in final diff (target 0) |
| P-4 | **Additive bias**: duplicated widgets/utils, needless abstractions | Symbol index + reuse candidates in context; reuse check on new public symbols; scope gate on touched files | Duplicate symbols introduced; files touched vs reference solution |
| P-5 | **Blind runtime**: RenderFlex overflow, broken layouts, misconfigured routes | Flutter: widget tests + overflow/a11y sweep at multiple sizes and text scales; servers: HTTP probes against the started server (status, JSON body, no unhandled exceptions in logs); CLIs: command probes; live-app checks via `dart mcp-server` (P1 feature) | Overflow/a11y failures escaping to review |
| P-6 | **Context rot** in long sessions | Plan / implement / repair / review each run in a fresh agent session fed a packed context | Pass rate vs. single-session baseline |
| P-7 | **Architecture drift** | Layer rules in `ritual.yaml` enforced by an import-graph gate | Layer violations in final diff (target 0) |
| P-8 | **Design-system drift**: the agent builds UI from raw Material widgets and literal colors/sizes when the project has its own design system (in-house component package, Mix tokens, forui, shadcn_ui) | Design system detected (pub package or in-house package/folder) and recorded in `ritual.yaml`; its components rank first as reuse candidates and are named in the pack's rules; the style gate checks against that system's tokens and flags raw widgets the system already wraps | Raw-widget and literal-value uses in final UI diffs where the design system has an equivalent (target 0) |

## 4. Core capabilities (MVP unless marked)

1. **`ritual init`** — deterministic project detection → `ritual.yaml`; asks only what can't be inferred.
2. **Project index** — analyzer-based symbol index + import graph of project code (generated files excluded).
3. **Task contract** — locked acceptance criteria, scope, gates, budget; validated by code.
4. **Autonomous run** — isolated plan → implement → verify → repair → review, in a git worktree.
5. **Deterministic gates** — codegen, format, fix, analyze, affected tests, scope, layers, reuse, Flutter overflow/a11y sweep, command probes, HTTP probes for Shelf/Dart Frog servers.
6. **Verification bundle** — diff, gate evidence, UI evidence, decision log, cost.
7. **MCP server** — index queries, context packs and `verify` exposed to *any* agent, interactive use included.
8. **Skills** — small, version-scoped Flutter/Dart guidance loaded only when the project uses that package.
9. *(P1)* Live runtime gate via `dart mcp-server` (launch, widget tree, runtime errors, screenshots).
10. *(P1)* Serverpod (its own `serverpod generate` codegen, migrations, Docker-backed Postgres/Redis, server+client+app tasks) and Jaspr (SSR/client components, rendered-HTML probes).
11. *(P2)* More agent runners.

## 5. Functional requirements

**Init**
- FR-1 Detect project kind (flutter_app, flutter_package, dart_package, dart_cli, dart_server with framework shelf | dart_frog | serverpod, dart_web with framework jaspr), pub workspace members, SDK versions (`.fvmrc`, `pubspec.lock`, `environment:`), frameworks from resolved dependencies, codegen builders, test setup (goldens present? `flutter_test_config.dart`?), lint set.
- FR-2 Infer layer candidates from directory structure and the import graph; present them for confirmation, never silently enforce.
- FR-3 Ask ≤ 5 questions, in one batch, only for things not inferable; write `ritual.yaml`.
- FR-4 Re-running init on a configured project shows a diff of the config; it never overwrites without confirmation.

**Index & context**
- FR-5 Index public declarations (classes, widgets, mixins, extensions, enums, top-level functions, providers) with signature, doc comment first line, file, and kind. Incremental by content hash. A cold index of 2k files finishes in < 60 s; an incremental update in < 5 s. **[R] targets**
- FR-6 Context packs are deterministic for the same inputs, carry a token budget, and never include generated files.

**Contract**
- FR-7 A contract holds: goal, acceptance criteria (each testable), scope (path globs allowed to change), UI targets (Flutter), command probes, HTTP probes (servers), gates, budget. `ritual task check` rejects contracts with untestable criteria (no observable outcome) or empty scope.

**Run**
- FR-8 All work happens in a git worktree on branch `ritual/<task-id>`; the user's working tree is never modified.
- FR-9 Every stage runs in a fresh agent session; stage outputs that drive control flow are structured JSON validated by code.
- FR-10 Gates run in fixed order; the first failing *blocking* gate produces a digest for repair.
- FR-11 Circuit breakers: max repair rounds (default 4), no-progress detection (same failure fingerprint twice), wall-clock and token budgets. On trip → status `blocked` with full evidence.
- FR-12 A flaky-test check reruns a failing test once before treating it as a real failure; flakes are reported.

**Review**
- FR-13 The bundle is one markdown file plus an artifacts folder: summary, criteria → evidence table, diff stat, gate results, UI images, reuse/scope warnings, decision log, token/time cost.
- FR-14 `ritual task revise <id> "<feedback>"` starts a new cycle from the existing branch with the feedback appended to the contract.

## 6. Non-functional requirements

- Implemented in Dart; installed with `dart pub global activate ritual_cli`. macOS + Linux for MVP.
- Uses the **project's** toolchain (FVM-aware); never a bundled SDK.
- No network calls except the agent runner's own and `pub get`. No telemetry by default.
- Every deterministic component has fixture-based tests. Gate behavior is reproducible offline.

## 7. Success metrics (measured by the eval suite, `doc/PLAN.md` §Testing)

- **Hidden-acceptance pass rate** ≥ baseline + 20 points (baseline = same agent, no Ritual). **[R]**
- **False-green rate** (bundle says green, hidden tests fail) ≤ 5%. This is the trust metric.
- **Zero-touch completion** (green with no human between contract and review) ≥ 60% on the eval suite.
- Tokens per successful task ≤ baseline (stage isolation and packing must pay for themselves).
- Median files touched ≤ 1.5× the reference solution.

## 8. MVP scope

In: Flutter apps, pure Dart packages/CLIs, and Shelf / Dart Frog servers; Claude Code as the first runner (Codex and Antigravity added in issue #41); init, index, contract,
run loop, the gates listed in §4.5, bundle, MCP server, ~8 skills; macOS/Linux; single-package projects
plus pub workspaces where the task targets one member.

## 9. Explicit non-goals

- An IDE, editor plugin, chat UI or web dashboard.
- Our own agent loop or model hosting (we drive existing agents).
- Rebuilding what `dart mcp-server` / Dart CLI already provide.
- Greenfield app/architecture scaffolding (`flutter create` + the user's choices cover it).
- Creating a design system or syncing it with design tools (Figma, tokens export). Ritual makes agents use the one the project already has.
- Auto-merge or pushing to remotes. Ritual stops at a local branch + bundle.
- Languages other than Dart; platform-native code (Kotlin/Swift) beyond what `flutter test` covers.
- Mid-run human chat. Humans can only abort a run, not steer it.
- Team/cloud features, billing, telemetry.
