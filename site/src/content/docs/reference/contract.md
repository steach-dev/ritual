---
title: "Task contract"
description: "Every key of contract.yaml and every verify value."
sidebar:
  order: 3
---

`.ritual/tasks/<id>/contract.yaml`: what the change must do, which paths it may touch, and how each
point is checked.
Check it with `ritual task check <id>`.

```yaml
id: greet-shout
kind: feature
goal: "greet --shout prints the greeting in capitals"
acceptance:
  - id: A1
    text: "greet --shout Ada prints HELLO, ADA"
    verify: probe
  - id: A2
    text: "The greeting function takes a shout flag"
    verify: unit_test
scope:
  allow: ["bin/**", "lib/**", "test/**"]
  deny_new_dependencies: true
probes:
  - criterion: A1
    run: "dart run bin/greet.dart --shout Ada"
    exit: 0
    stdout_contains: "HELLO, ADA"
```

| Key | Required | Meaning |
|---|---|---|
| `id` | yes | Lowercase letters, digits, hyphens. |
| `kind` | yes | `feature` or `fix`. |
| `goal` | yes | What the change should achieve. |
| `acceptance[]` | yes | `id`, `text`, `verify`. At most a third may use `review`. |
| `scope.allow[]` | yes | Path globs the task may change. Each must point at an existing file or folder. |
| `scope.deny_new_dependencies` | no | `true` also refuses `pubspec.lock` changes. |
| `ui_targets[]` | no | Widget names, or `{new: Name}` for one the task creates. Flutter only. |
| `probes[]` | no | `run` (shell command), `criterion`, `exit`, `stdout_contains`. |
| `http_probes[]` | no | `method`, `path`, `expect`, `criterion`, `json` (request body). |
| `gates` | no | `default`, or a list of gate names to run. |
| `budget.repair_rounds` | no | Overrides `budgets.repair_rounds`. |
| `notes[]` | no | Feedback added by `ritual task revise`. |

## `verify` values

| Value | Proven by | Needs |
|---|---|---|
| `widget_test` | A test whose name starts `<id>:`, in a test file the change touched | Flutter project |
| `unit_test` | A test whose name starts `<id>:`, in a test file the change touched | |
| `probe` | A `probes` entry naming the criterion | |
| `http_probe` | An `http_probes` entry naming the criterion | Server project |
| `review` | The review stage | |

## `http_probes[].expect`

| Key | Required | Meaning |
|---|---|---|
| `status` | yes | Response status. |
| `json_subset` | no | The response JSON holds at least these keys and values. Lists must match item by item. |
| `body_contains` | no | Text the response body includes. |
