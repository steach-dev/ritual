---
title: ritual.yaml reference
description: Every configuration key in ritual.yaml, defaults, and autonomous runner differences.
sidebar:
  label: ritual.yaml
  order: 4
---

`ritual.yaml` lives at your project root and should be committed to git. Unknown keys are
rejected with exit code `78`.

```yaml
version: 1

runner:
  kind: claude_code
  # model: claude-sonnet-4-6

generated_globs:
  - "**/*.g.dart"
  - "**/*.freezed.dart"
  - "**/*.gr.dart"
  - "**/*.mocks.dart"

# codegen:
#   command: "dart run build_runner build --delete-conflicting-outputs"

frameworks:
  state: riverpod

layers:
  - name: presentation
    paths: ["lib/features/*/presentation/**"]
    may_import: [domain, core]
  - name: domain
    paths: ["lib/features/*/domain/**"]
    may_import: [core]
  - name: data
    paths: ["lib/features/*/data/**"]
    may_import: [domain, core]
  - name: core
    paths: ["lib/core/**"]
    may_import: []

rules:
  - id: no-navigator-push
    paths: ["lib/**"]
    exclude: ["lib/core/routing/**"]
    forbid_call: ["Navigator.push", "Navigator.of"]
    message: "Use GoRouter (context.go / context.push) instead of Navigator."
    severity: error

ui:
  sweep:
    auto: true
    max_auto_files: 5
    surfaces:
      - { width: 360, height: 640, text_scale: 2.0 }
      - { width: 390, height: 844, text_scale: 1.0 }
      - { width: 1280, height: 800, text_scale: 1.0 }
    guidelines: [tap_target, labels, contrast]
    isolate_per_file: false
  max_build_lines: 120
  theme_files:
    - "lib/theme/**"
  # design_system:
  #   package: app_ui
  #   components: ["packages/app_ui/lib/src/widgets/**"]
  #   tokens: ["packages/app_ui/lib/src/tokens/**"]

tests:
  require_for_new_public_api: true

enforce:
  preset: standard
  # format: block
  # style: block

gates:
  custom:
    - name: l10n
      run: "flutter gen-l10n && git diff --exit-code lib/l10n/"
      blocking: true
      timeout_seconds: 120

budgets:
  repair_rounds: 4
  run_minutes: 45
  run_usd: 5.0
```

## Keys

| Key | Default | Meaning |
|---|---|---|
| `version` | Required (`1`) | Schema version. |
| `runner.kind` | `claude_code` | Agent CLI for `ritual run` and `ritual task new --agent`: `claude_code`, `antigravity`, or `codex`. |
| `runner.model` | Agent default | Optional model name passed to the runner CLI. |
| `generated_globs` | `**/*.g.dart`, `**/*.freezed.dart`, `**/*.gr.dart`, `**/*.mocks.dart` | Globs protected by G0 (`guard`) and skipped by G2/G3/G10/G11. `ritual init` also adds `.dart_frog/**`, `build/**`, `lib/src/generated/**`, or `lib/flutter_flow/**` when detected. |
| `codegen.command` | Auto-detected | Override command run by G1 (`codegen`). Supports quoted arguments. |
| `frameworks.<category>` | Auto-detected | Preferred framework when a repo depends on multiple (e.g. `state: riverpod`). Also filters conflicting skills. |
| `layers` | `[]` | Architecture layer rules enforced by G5 (`layers`). |
| `rules` | `[]` | Declarative AST team rules (`id`, `paths`, `exclude?`, `forbid_import?`, `forbid_call?`, `message`, `severity?: error \| warn`) enforced by G5 and surfaced in `ritual_conventions`. |
| `ui.sweep.auto` | `true` | Automatically sweep changed/affected Flutter widget tests (`flutter_test` + `testWidgets`) even without a task contract. |
| `ui.sweep.max_auto_files` | `5` | Cap on widget test files auto-swept per run without a contract (capped at `3` in `--affected` mode). |
| `ui.sweep.surfaces` | `360×640@1.0`, `360×640@2.0`, `1280×800@1.0` | Screen sizes and text scales swept by G8 (`sweep`). Mobile-only apps omit `1280×800`. |
| `ui.sweep.guidelines` | `[tap_target, labels, contrast]` | Accessibility guidelines checked by G8 (`tap_target`, `labels`, `contrast`, or `[]` to disable). |
| `ui.sweep.isolate_per_file` | `false` | When `true`, G8 runs each swept widget test file in its own `flutter test` invocation to avoid global singleton (`GetIt`) collisions. |
| `ui.max_build_lines` | `120` | Line limit for touched `build()` methods before `oversized_build` fires in G11. |
| `ui.theme_files` | Auto-detected | File globs exempt from G11 (`style`) literal color/fontSize/l10n warnings. `ritual init` auto-detects `lib/**/theme/**` and `*theme*`/`*colors*`/`*palette*` files in Flutter apps. |
| `ui.design_system` | `null` | `{package?, components[], tokens[]}` indexed for `ritual_conventions`, G10, and G11. |
| `tests.require_for_new_public_api` | `true` | Surfaces in `ritual_conventions` and context packs, and checks newly added public `lib/` declarations for covering tests in G6 (`tests`). |
| `enforce.preset` | `standard` | Enforcement strictness: `relaxed`, `standard` (blocks test tampering, design-system `raw_widget` bypasses, controller leaks, `controller_in_build`, and `riverpod_watch_in_callback`), or `strict` (blocks all quality checks). |
| `enforce.<check>` | From preset | Per-check override (`block`, `warn`, `off`) for `format`, `reuse`, `style`, `raw_widget`, `quality`, `quality_soft`, `untested_api`, `test_tampering`. |
| `gates.custom` | `[]` | Deterministic shell gates run by G13 (`name`, `run`, `blocking?: true`, `timeout_seconds?: 120`). |
| `budgets.repair_rounds` | `4` | Maximum repair rounds in `ritual run`. |
| `budgets.run_minutes` | `45` | Wall-clock limit for `ritual run` (preserved across `--resume`). |
| `budgets.run_usd` | `5.0` | Spend limit for `ritual run` (enforced on Claude Code; Antigravity and Codex do not report USD cost, so `run_minutes` bounds them). |

## Runner

| Boundary | `claude_code` | `antigravity` | `codex` |
|---|---|---|---|
| Read-only stages (`plan`, `review`) | Edits & Bash denied | `--mode plan`, `write_file`/`edit_file` denied | `--sandbox read-only` |
| Allowed edit commands | `dart`, `flutter`, `fvm`, `dart_frog`, `serverpod` | `dart`, `flutter`, `fvm`, `dart_frog`, `serverpod` | Workspace sandbox |
| `git` commands | Denied | Denied | Not blocked |
| Web / sub-agents | Denied | Not blocked | Sandbox network rules |
| MCP servers | `ritual` + `dart` per-stage | From plugin (`ritual setup antigravity` / `.agents/plugins/ritual`) | `ritual` + `dart` via `-c` |
| Cost budget (`run_usd`) | Enforced | Time budget only (`run_minutes`) | Time budget only (`run_minutes`) |
