---
title: FAQ
description: Direct answers to common questions about Ritual's cost, safety, speed, and workflow.
sidebar:
  label: FAQ
  order: 2
---

## Does `ritual verify` call an LLM or cost money?

No. `ritual verify`, `ritual mcp`, `ritual doctor`, `ritual index`, `ritual find`, and
`ritual context` are 100% local and deterministic. Only `ritual run` and `ritual task new --agent`
start agent sessions billed to your own agent account.

## Do I need to write `contract.yaml` files to use Ritual?

No. Connecting your agent (`ritual setup <agent>` / Claude plugin) plus `ritual init` gives you
MCP project intelligence, matching Dart/Flutter skills, and automatic stop-hook verification with
zero contracts. Contracts are only needed for acceptance-criterion coverage (G7), Flutter UI
sweeps (G8), CLI/HTTP probes (G9), or autonomous `ritual run`.

## Will `ritual verify` or the stop hook rewrite my files?

No. `ritual verify` is read-only by default. Pass `ritual verify --fix` when you want Ritual to
apply `dart format` and `dart fix`. Autonomous `ritual run` passes `--fix` inside its isolated git
worktree only.

## Does the stop hook slow down normal Q&A chat turns?

No. If you ask your agent a question without editing `.dart` files or `pubspec.yaml` — even on a
dirty working tree — the stop hook detects an unchanged Dart fingerprint and exits `0` in under
50 ms. Cancelled turns also exit immediately.

## What happens to my existing analyzer debt or broken tests?

Pre-existing analyzer errors/warnings and pre-existing failing tests are baselined against `base`
(default `HEAD`) and do not fail your change. When your working tree analyzes with zero
errors/warnings, Ritual skips creating a base worktree altogether to stay fast.

## Does Ritual work with Melos, Dart pub workspaces, and Flutter flavors?

Yes. `ritual init` and `ritual verify` detect `melos.yaml` packages, Dart `workspace:` members,
and Flutter flavor entrypoints (`lib/main_*.dart`).

## Does Ritual support Windows?

Yes. Ritual supports macOS, Linux, and Windows (Dart 3.8+). G12 (`live`) requires macOS and skips
cleanly on Windows and Linux.

## Key terms

- **Gate (`G0`–`G12`):** one deterministic check in `ritual verify`. Blocking gates fail exit code `1`; non-blocking gates (`format`, `fix`, `reuse`, `style`) warn.
- **Skill:** a focused Markdown guide (bundled or in `.ritual/skills/*.md`) loaded based on your project's dependencies.
- **Contract:** optional `.ritual/tasks/<id>/contract.yaml` defining acceptance criteria, scope, UI targets, and probes.
- **Bundle:** `.ritual/runs/<task>/<n>/bundle.md`, the evidence report from an autonomous `ritual run`.
