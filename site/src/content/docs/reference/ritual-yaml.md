---
title: "ritual.yaml"
description: "Every key of ritual.yaml, its default and its meaning."
sidebar:
  order: 2
---

Project settings, at the project root. `ritual init` writes it. Only `version` is required.
Unknown keys and wrong types are errors.

```yaml
version: 1
codegen:
  command: null
generated_globs:
  - "**/*.g.dart"
  - "**/*.freezed.dart"
layers:
  - name: domain
    paths: ["lib/domain/**"]
    may_import: []
  - name: data
    paths: ["lib/data/**"]
    may_import: ["domain"]
ui:
  theme_files: ["lib/theme/**"]
  sweep:
    surfaces:
      - width: 360
        height: 640
        text_scale: 2
tests:
  require_for_new_public_api: true
budgets:
  repair_rounds: 4
  run_minutes: 45
  run_usd: 5
runner:
  kind: claude_code
  model: null
```

| Key | Default | Meaning |
|---|---|---|
| `version` | required | `1`. |
| `codegen.command` | by project | Replaces the code generation command: `dart_frog build`, `serverpod generate` or `build_runner build`. Split on spaces; no shell. |
| `generated_globs` | `*.g.dart`, `*.freezed.dart`, `*.gr.dart`, `*.mocks.dart` | Files that are generated and must not be edited by hand. |
| `frameworks.<category>` | detected | Which framework to use when a project has several; see [frameworks](#frameworks). |
| `layers[]` | none | `name`, `paths` (globs, at least one), `may_import` (layer names). |
| `ui.theme_files` | none | Files allowed to hold literal colors and text styles. |
| `ui.design_system` | none | `package`, `components` (globs), `tokens` (globs). |
| `ui.sweep.surfaces[]` | 360×640 at text scale 1 and 2, 1280×800 | `width`, `height`, `text_scale` (default 1). `init` omits the wide surface for phone-only projects. |
| `tests.require_for_new_public_api` | `true` | A rule given to agents. No gate checks it. |
| `budgets.repair_rounds` | `4` | Repair rounds before a run is blocked. |
| `budgets.run_minutes` | `45` | Wall-clock limit, checked between steps. |
| `budgets.run_usd` | `5` | Spend limit for one run. |
| `runner.kind` | `claude_code` | The only runner. |
| `runner.model` | Claude Code's default | Model passed to the runner. |

## Frameworks

Each category takes one of its framework names, for example `frameworks: {state: riverpod}`.

| Category | Names |
|---|---|
| `state` | `riverpod`, `bloc`, `provider`, `getx`, `mobx`, `signals`, `redux`, `stacked` |
| `routing` | `go_router`, `auto_route`, `beamer` |
| `models` | `freezed`, `json_serializable`, `built_value`, `dart_mappable` |
| `di` | `get_it`, `injectable` |
| `server` | `serverpod`, `dart_frog`, `shelf` |
| `web` | `jaspr` |
| `design` | `mix`, `forui`, `shad`, `shadcn_flutter`, `moon_design`, `fluent_ui`, `macos_ui` |
