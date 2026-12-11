# Ritual

A Dart CLI and MCP server that runs AI coding agents on Dart and Flutter tasks inside deterministic verification gates.

You align on scope and acceptance criteria at the start, Ritual runs an existing agent (Claude Code first) in an isolated git worktree through Dart's own toolchain until every gate passes or a circuit breaker trips, and you review the branch and verification bundle at the end.

## Why Ritual exists

Generic coding agents edit Dart files but miss Dart-specific failure modes: forgotten `build_runner` runs, hand edits to `.g.dart` or `.freezed.dart` files, deprecated APIs from stale training data, duplicated widgets, broken layer boundaries, and RenderFlex overflows that only appear at narrow widths or large text scales.

Ritual moves those checks out of prompts and into code. It reads `pubspec.yaml`, `pubspec.lock`, `.fvmrc`, and your Dart AST directly, packs a budgeted context without generated noise, and refuses to mark a task green until the project's own toolchain confirms it.

## Status

Early implementation (M0). Deterministic project tooling, context packing, MCP server, and the first five gates are built and tested (143 tests across 5 real fixture projects). Autonomous task runs are next.

- **Working today:** `ritual doctor`, `ritual init`, `ritual index`, `ritual find`, `ritual context`, `ritual mcp`, `ritual.yaml` schema/validation/diff, and gates G0 through G4 (guard, codegen, format, fix, analyze).
- **Stubbed (exit code 70):** `ritual verify` (wiring gates G5 through G11), `ritual task` (contract schema and validation), and `ritual run` (worktree orchestrator, Claude Code runner, review stage, `bundle.md`).
- **Planned (P1):** Live runtime checks via `dart mcp-server`, Serverpod (`serverpod generate`, Docker Postgres/Redis, migrations), and Jaspr (rendered-HTML probes).

See [feature_list.json](feature_list.json) and [progress.md](progress.md) for exact progress.

## Prerequisites and setup

- Dart SDK `^3.9.0` (macOS or Linux)
- Target project's own Dart/Flutter SDK on `PATH` or pinned via `.fvmrc` (Ritual resolves the project toolchain and never bundles an SDK)

Run from a local checkout:

```bash
dart pub get
dart run bin/ritual.dart --help
```

Or activate locally as `ritual`:

```bash
dart pub global activate --source path .
ritual --help
```

## CLI commands

| Command | Status | What it does |
| --- | --- | --- |
| `ritual doctor [project-dir]` | Live | Detects project kind, frameworks, platforms, traits, SDK constraints (`pubspec.yaml` and `pubspec.lock`), and FVM/PATH toolchain. Prints JSON; exits `1` on SDK mismatch or unsupported pre-null-safety projects. |
| `ritual init [project-dir]` | Live | Detects the project, builds the index, proposes layer rules and Flutter sweep surfaces, asks one short batch of questions, writes `ritual.yaml`, updates `.gitignore` for runtime paths, and optionally appends a Ritual section to `AGENTS.md` or `CLAUDE.md`. Rerunning shows a path-level diff and asks before replacing. |
| `ritual index [project-dir]` | Live | Builds or incrementally updates `.ritual/index.json` using `package:analyzer` (`parseString`). Attributes generated part declarations to their owner file. Measured at 0.24 s cold and 0.11 s incremental on 2,000 files (AOT). |
| `ritual find <query> [--kind <kind>] [--similar] [--project <dir>]` | Live | Searches indexed public symbols by name (exact, prefix, substring) or by token overlap with `--similar` (`AppPrimaryButton` matches `ButtonPrimary`). |
| `ritual context "<goal>" [--budget <tokens>] [--project <dir>]` | Live | Prints a deterministic, token-budgeted markdown context pack: goal, `ritual.yaml` rules + `AGENTS.md`/`CLAUDE.md`, top 8 related non-generated files, 1-hop dependency signatures, and reuse candidates. |
| `ritual mcp [--project <dir>]` | Live | Starts the stdio MCP server for the target project. |
| `ritual verify` | Stub (`feat-012`) | Runs the gate pipeline on current changes and prints the gate table. |
| `ritual task` | Stub (`feat-013`) | Creates, validates, or revises `.ritual/tasks/<id>/contract.yaml`. |
| `ritual run` | Stub (`feat-015`) | Runs plan, implement, verify, repair, and review in a git worktree (`ritual/<task-id>`) and writes `.ritual/runs/<task>/<run>/bundle.md`. |

Examples:

```bash
# Inspect a Flutter or Dart project and check SDK compatibility
ritual doctor fixtures/flutter_riverpod_app

# Configure ritual.yaml interactively
ritual init path/to/project

# Check for an existing widget before creating a new one
ritual find PrimaryButton --kind widget --similar --project path/to/project

# Build a 6,000-token context pack for a task
ritual context "Add avatar upload to profile screen" --budget 6000 --project path/to/project
```

## MCP server

`ritual mcp` exposes Ritual's index and context tools over stdio so interactive agents can use them directly. Every tool call refreshes the index incrementally before answering.

| Tool | Arguments | What it returns |
| --- | --- | --- |
| `ritual_find` | `query`, optional `kind` | Matching public symbols with file, line, and signature |
| `ritual_similar` | `name`, optional `kind` | Existing symbols sharing the same domain words (call before adding a new class or widget) |
| `ritual_context` | `goal`, optional `budget_tokens` | Budgeted markdown context pack for the goal |
| `ritual_conventions` | *(none)* | Active rules from `ritual.yaml` (generated globs, layers, test rules, framework overrides) |
| `ritual_dependents` | `path` | Project files that import `path` and transitive test files under `test/` |

`ritual_verify` and `ritual_contract_check` will join the server when `feat-012` and `feat-013` land. For Dart runtime tooling (`analyze_files`, `read_package_uris`, `launch_app`, `widget_inspector`, `get_runtime_errors`), Ritual delegates to the SDK's own `dart mcp-server`.

## Configuration (`ritual.yaml`)

`ritual.yaml` is committed to the repository and stores **decisions only**. Facts Ritual can detect on disk (SDK versions, FVM pin, project kind, frameworks, codegen builders, goldens) are re-read on every run so they cannot drift.

```yaml
version: 1
codegen:
  command: null
generated_globs:
  - "**/*.g.dart"
  - "**/*.freezed.dart"
  - "**/*.gr.dart"
  - "**/*.mocks.dart"
frameworks:
  state: "riverpod"
layers:
  - name: "presentation"
    paths: ["lib/features/*/presentation/**"]
    may_import: ["domain", "core"]
  - name: "domain"
    paths: ["lib/features/*/domain/**"]
    may_import: ["core"]
  - name: "data"
    paths: ["lib/features/*/data/**"]
    may_import: ["domain", "core"]
  - name: "core"
    paths: ["lib/core/**"]
    may_import: []
ui:
  theme_files: ["lib/core/theme/**"]
  sweep:
    surfaces:
      - { width: 360, height: 640, text_scale: 1.0 }
      - { width: 360, height: 640, text_scale: 2.0 }
      - { width: 1280, height: 800, text_scale: 1.0 }
tests:
  require_for_new_public_api: true
budgets:
  repair_rounds: 4
  run_minutes: 45
  run_usd: 5.0
runner:
  kind: "claude_code"
  model: null
```

Validation reports every error with its exact path (for example `layers[1].may_import[0]: unknown layer "domian"`). Runtime artifacts (`.ritual/index.json`, `.ritual/runs/`, `.ritual/wt/`) are gitignored.

## Verification pipeline

When `ritual run` is complete, every task runs in a fresh git worktree on branch `ritual/<task-id>` through isolated agent stages:

```
ritual init ──► ritual.yaml
contract    ──► .ritual/tasks/<id>/contract.yaml

ritual run <id>
  worktree ─► Context Pack ─► PLAN (fresh agent) ─► plan.json
                           ─► IMPLEMENT (fresh agent) ─► edits
                           ─► GATES (G0..G11, code) ──fail──► Digest ─► REPAIR (fresh agent)
                           ─► REVIEW (fresh read-only agent) ─► findings.json
                           ─► .ritual/runs/<id>/<run>/bundle.md + artifacts/
```

Gates run in fixed order; the first blocking failure skips later gates and emits a capped failure digest for the repair stage.

| Gate | Blocking | Status | Mechanism |
| --- | --- | --- | --- |
| **G0 guard** | Yes | Built | Blocks hand edits to generated files, out-of-scope paths, and unapproved `pubspec.yaml`/`pubspec.lock` changes |
| **G1 codegen** | Yes | Built | Runs `codegen.command` or `dart run build_runner build` when a changed file references a generated file or `build.yaml` changed |
| **G2 format** | No (auto-fix) | Built | Runs `dart format` on changed non-generated files and warns with rewritten paths |
| **G3 fix** | No (auto-fix) | Built | Runs `dart fix --apply` per changed non-generated file and warns with rewritten paths |
| **G4 analyze** | Yes | Built | Runs `dart analyze --format=machine`; cancels pre-existing baseline diagnostics by `(file, code, message)` multiset; fails on errors, warnings, and `deprecated_member_use*` on added lines |
| **G5 layers** | Yes | Planned | Checks changed-file imports against `layers[].may_import` |
| **G6 tests** | Yes | Planned | Runs affected tests (`testsFor`) first, then full suite with `--reporter json` and one flake rerun |
| **G7 contract coverage** | Yes | Planned | Verifies every `widget_test` and `unit_test` criterion maps to a passing test containing its criterion ID |
| **G8 UI sweep** | Yes | Planned | Reruns criterion widget tests across configured `width x height @ text_scale` surfaces with real fonts; fails on layout overflow or accessibility guideline violations |
| **G9 probes** | Yes | Planned | Runs CLI command probes and Shelf/Dart Frog HTTP probes (status, JSON subset, clean stderr) |
| **G10 reuse** | No (warn) | Planned | Flags new public symbols that collide with existing ones via `similar()` |
| **G11 style** | No (warn) | Planned | Flags hard-coded `Color`/`TextStyle` literals outside theme files |

## Non-goals

- An IDE, editor plugin, chat UI, or web dashboard
- A custom agent loop or model host (Ritual drives existing agent CLIs)
- Rebuilding what `dart mcp-server`, `dart analyze`, `dart fix`, `dart test`, or `build_runner` already provide
- Greenfield app or architecture scaffolding
- Auto-merging or pushing to remotes (Ritual stops at a local branch and `bundle.md`)
- Mid-run interactive chat (humans align at the contract, abort if needed, and review at the end)
- Languages other than Dart, or cloud/team telemetry

## Repository layout

```
bin/ritual.dart      CLI entrypoint
lib/src/
  commands/          CLI subcommands (doctor, init, index, find, context, mcp)
  config/            ritual.yaml model, validating reader, YAML writer, diff
  context/           Deterministic budgeted context packer
  detect/            ProjectProfile, frameworks, platforms, traits
  doctor/            Toolchain vs pubspec/lockfile health checks
  gates/             Gate runner, ChangeSet, G0 guard, G1 codegen, G2 format, G3 fix, G4 analyze
  index/             Syntactic analyzer index and import graph (.ritual/index.json)
  init/              Layer and sweep surface proposals for ritual init
  layers/            Import-graph layer checking
  mcp/               Stdio MCP server (package:dart_mcp)
  toolchain/         FVM-aware dart/flutter resolution and subprocess runner
fixtures/            5 real Dart/Flutter projects used by tests (riverpod, bloc, dart_pkg, dart_cli, shelf_server)
test/                Given-When-Then unit, golden, and fixture tests
docs/                PRD.md, ARCHITECTURE.md, PLAN.md, spikes/, research/
```

## Development and verification

Run the full local verification script before committing:

```bash
./init.sh
```

`./init.sh` validates `feature_list.json`, checks required docs, runs `dart pub get`, `dart format --output=none --set-exit-if-changed .`, `dart analyze --fatal-infos`, `dart_code_linter` metric checks on `lib/`, and `dart test`.

Slow tests (fixture suites and the 2,000-file index benchmark) are tagged `slow`:

```bash
dart test -t slow
```

## Blueprint documents

- [docs/PRD.md](docs/PRD.md): product requirements, target users, MVP scope, and success metrics
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): component boundaries, gate specifications, runner contract, and server/web support
- [docs/PLAN.md](docs/PLAN.md): build order, spikes, evaluation design, and open questions
- [AGENTS.md](AGENTS.md): contributor and coding-agent rules for this repository
