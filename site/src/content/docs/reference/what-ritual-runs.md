---
title: "What Ritual runs on your machine"
description: "Every command Ritual runs on your machine, and when. Read before running it on code you did not write."
sidebar:
  label: What Ritual runs
  order: 9
---

Ritual runs code with your user account's permissions. It is not a sandbox.

| What | When |
|---|---|
| Your tests, and `build_runner`, `dart_frog` or `serverpod` | `ritual verify`, `ritual run` |
| The `codegen.command` in `ritual.yaml` | The codegen gate |
| The `run` commands of a contract's probes, through `sh` | The probes gate |
| Your server, started on a local port | The probes gate, for HTTP probes |
| Your app, built and launched | The live gate, on macOS |
| `docker compose up` and, if Ritual started the services, `down` (volumes are kept) | Serverpod tests and probes |
| Your tests and the other gates, when your agent finishes a turn that changed Dart files | The agent's stop hook (the Claude Code plugin, or the hooks `ritual init --agent` writes), in projects with `ritual.yaml` |
| Everything `ritual verify` runs, when an agent calls `ritual_verify` | `ritual mcp` |
| The agent named by `runner.kind` (Claude Code, Codex or Antigravity), which reads your code, sends it to its model provider and edits files | `ritual run`, `ritual task new --agent` |

`ritual run` works in a git worktree at `.ritual/wt` and commits to a `ritual/<task>` branch, so
your checkout keeps its files. A worktree separates files only: the commands above can still
reach the rest of your machine and network.

`ritual run` is billed to your agent's account. With Claude Code, `budgets.run_usd` in
`ritual.yaml` caps one run, 5 USD by default. Codex and Antigravity do not report cost, so only
`budgets.run_minutes` limits them.

## Before you run

- Read a contract's probes, and `codegen.command`, if you did not write them.
- Do not run Ritual on a repository you do not trust.
- Keep production credentials out of the environment your tests and server read.
