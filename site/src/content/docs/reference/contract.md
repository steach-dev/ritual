---
title: contract.yaml reference
description: Schema and validation rules for task contracts at .ritual/tasks/<id>/contract.yaml.
sidebar:
  label: contract.yaml
  order: 5
---

Task contracts live at `.ritual/tasks/<id>/contract.yaml` and are validated with `ritual task check <id>`
(or `ritual_contract_check` over MCP).

```yaml
id: avatar
kind: feature
goal: Show the user's avatar on the profile screen, falling back to initials when absent.
acceptance:
  - id: A1
    text: Shows the avatar image when photoUrl is set
    verify: widget_test
  - id: A2
    text: Shows uppercase initials when photoUrl is null
    verify: widget_test
  - id: A3
    text: Matches existing profile header typography and spacing
    verify: review
scope:
  allow:
    - "lib/features/profile/**"
    - "test/features/profile/**"
  deny_new_dependencies: true
ui_targets:
  - ProfileScreen
  - { new: UserAvatar }
gates: default
```

## Fields

| Field | Required | Rules |
|---|---|---|
| `id` | Yes | Matches `[a-z0-9][a-z0-9_-]*` and the task folder name. |
| `kind` | Yes | `feature`, `fix`, `refactor`, or `chore`. |
| `goal` | Yes | Non-empty summary of what the change should accomplish. |
| `acceptance` | Yes | Non-empty list of `{id, text, verify}`. Unique `id`s. At most 1/3 may use `verify: review` (so you need ≥ 3 criteria before adding a `review` criterion). |
| `acceptance[].verify` | Yes | `unit_test`, `widget_test` (Flutter only), `probe` (needs matching `probes[]`), `http_probe` (server or Jaspr project + matching `http_probes[]`), or `review`. |
| `scope.allow` | Yes | Non-empty list of path globs. Fixed path prefix must exist on disk, or its immediate parent must exist (allowing new folders like `lib/features/new_feature/**`). |
| `scope.deny_new_dependencies` | No (`false`) | When `true`, G0 fails if `pubspec.yaml` adds dependencies or `pubspec.lock` changes. |
| `ui_targets` | No | Flutter only. Existing widget names (must exist in the symbol index) or `{new: WidgetName}` for widgets the task creates. Enables G8 (`sweep`) and G12 (`live`). |
| `probes` | No | List of `{criterion?, run, exit_code?, stdout_contains?}` for G9 CLI probes. |
| `http_probes` | No | List of `{criterion?, method, path, status, json?, json_subset?, body_contains?}` for G9 server/Jaspr probes. |
| `gates` | No (`default`) | Either `default` (all 13 gates) or an explicit list of gate names (`guard`, `codegen`, `format`, `fix`, `analyze`, `layers`, `tests`, `contract`, `sweep`, `probes`, `reuse`, `style`, `live`). |
