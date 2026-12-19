---
title: Write a task contract (and probes)
description: Define acceptance criteria, scopes, CLI probes, HTTP probes, and compose services for ritual verify --task and ritual run.
sidebar:
  label: Write a contract
  order: 3
---

Interactive agent mode works with **no contracts at all**. Write a task contract when you want
Ritual to verify specific acceptance criteria (G7), run responsive Flutter sweeps (G8), probe a
CLI or HTTP server (G9), or execute an autonomous `ritual run`.

## Creating and validating a contract

```bash
ritual task new avatar "Add an avatar to the profile screen" --agent   # interactive intake
ritual task new avatar "Add an avatar to the profile screen"           # blank template
ritual task check avatar                                               # validate before running
```

Contracts live at `.ritual/tasks/<id>/contract.yaml`. See the full schema in
[contract.yaml reference](/reference/contract/).

## Acceptance criteria

Every criterion needs an `id` (`A1`, `A2`, …), clear `text`, and a `verify` check:

| `verify` value | How Ritual proves it |
|---|---|
| `unit_test` | A passing test in G6 whose name contains `A1:` (or `A1 `) |
| `widget_test` | A passing Flutter widget test in G6 + included in G8 sweep |
| `probe` | A passing shell command in `probes:` referencing this `criterion` |
| `http_probe` | A passing HTTP request in `http_probes:` referencing this `criterion` |
| `review` | Checked by the reviewer stage (at most 1/3 of criteria — needs ≥ 3 criteria) |

## Scopes

`scope.allow` restricts which files G0 permits the change to touch. Folder globs may point to an
existing directory (`lib/features/profile/**`) or a brand-new folder under an existing parent
(`lib/features/avatar/**` when `lib/features/` exists). Set `deny_new_dependencies: true` to block
unrequested `pubspec.yaml` / `pubspec.lock` edits.

## Adding CLI probes (G9)

For Dart CLIs or any shell-observable behavior, add `probes:` (60 s timeout per command):

```yaml
acceptance:
  - id: A1
    text: Prints usage and exits 0 on --help
    verify: probe
probes:
  - criterion: A1
    run: dart run bin/app.dart --help
    exit_code: 0
    stdout_contains: "Usage:"
```

## Adding HTTP probes (G9)

Supported for **Shelf**, **Dart Frog**, **Jaspr (server mode)**, and **Serverpod** projects.
Ritual starts the server on a free port (`PORT` or `SERVERPOD_API_SERVER_PORT`), waits up to 60 s
for readiness, sends each probe (30 s request timeout), checks for uncaught exceptions in server
logs, and shuts the server down:

```yaml
acceptance:
  - id: A2
    text: Health endpoint returns JSON ok
    verify: http_probe
http_probes:
  - criterion: A2
    method: get
    path: /health
    status: 200
    json_subset: { status: ok }
```

For HTML responses (such as Jaspr), use `body_contains: "<h1>Welcome</h1>"` instead of
`json_subset`.

### Serverpod databases and Compose services

On Serverpod projects with a `docker-compose.yaml` / `compose.yaml`, Ritual runs
`docker compose up --detach --wait` before G6 tests and G9 probes, and stops services it started
afterwards (keeping volumes intact).
