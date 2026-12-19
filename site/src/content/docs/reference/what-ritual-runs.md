---
title: What Ritual runs (Safety)
description: Every external command Ritual executes during verify, hooks, MCP calls, and autonomous runs.
sidebar:
  label: What Ritual runs
  order: 8
---

Ritual is a verification harness, **not a security sandbox**. It executes your project's own tools
and tests directly on your machine under your user account. Read a repo's `ritual.yaml` and
`contract.yaml` before running Ritual on code you did not write.

## Commands by mode

### `ritual verify` (default, read-only) & `ritual hook stop`
- `git` (`diff`, `status`, `ls-files`, `show`, `worktree` only when errors/warnings or test
  failures require baselining).
- Project codegen when G1 triggers (`dart run build_runner build --delete-conflicting-outputs`,
  `dart_frog build`, `serverpod generate`, or `codegen.command` from `ritual.yaml`).
- `dart format --output=none --set-exit-if-changed` and `dart fix --dry-run` (read-only).
- `dart analyze --format=machine` and `dart test` / `flutter test`.
- With `--task`: G8 temporary widget sweep test (`test/ritual_sweep_test.dart`, deleted in
  `finally`), G9 `probes` shell commands (`sh -c`, 60 s timeout), G9 `http_probes` (starts your
  server on localhost; on Serverpod runs `docker compose up/down`), and G12 macOS debug build +
  `dart mcp-server` launch.

### `ritual verify --fix`
- Same as above, plus `dart format` and `dart fix --apply` on changed non-generated Dart files.

### `ritual mcp`
- Read-only AST indexing and queries (writes `.ritual/index.json` only when files changed).
- `ritual_verify` runs read-only `ritual verify`.

### `ritual run` & `ritual task new --agent`
- Launches your configured coding agent CLI (`claude`, `agy`, or `codex`) billed to your account.
- Works inside `.ritual/wt/<task>` on branch `ritual/<task>`. Commits inside that worktree only;
  never merges, rebases, or pushes to remotes.
- See [runner boundaries](/reference/ritual-yaml/#runner) for what each agent CLI enforces.
