---
title: Troubleshooting
description: Common setup, PATH, FVM, MCP, hook, and gate errors and how to fix them.
sidebar:
  label: Troubleshooting
  order: 1
---

## `ritual: command not found` (or GUI agent cannot start `ritual mcp`)

1. Confirm pub's bin directory is on your shell `PATH` (`export PATH="$PATH:$HOME/.pub-cache/bin"`).
2. On macOS, GUI apps (Antigravity IDE, Cursor, Claude Desktop) often do not inherit shell `PATH`.
   - For Antigravity, re-run `ritual setup antigravity --force` — it automatically pins the full
     resolved binary path (e.g. `/Users/<you>/.pub-cache/bin/ritual`) inside
     `~/.gemini/config/plugins/ritual/mcp_config.json`.
   - For other GUI agents, replace `"command": "ritual"` with the output of `which ritual`.

## `ritual doctor` reports Dart/Flutter SDK mismatch

- Check `ritual doctor` output to see whether Ritual resolved `via path` or `via fvm <version>`.
- Ritual only reads `.fvmrc` / `.fvm/fvm_config.json` inside your project or git repository (never
  your global `~/.fvmrc`). If your repo has a stale `.fvmrc`, update it or install that FVM
  version (`fvm install`).

## Antigravity does not show Ritual's MCP tools

- Antigravity discovers workspace MCP servers inside **plugins** (`.agents/plugins/ritual/` or
  global `~/.gemini/config/plugins/ritual/`), not bare `.agents/mcp_config.json`.
- If you initialized with an older Ritual version, delete `.agents/mcp_config.json` and run
  `ritual setup antigravity` (global) or `ritual init --yes --agent antigravity` (per-project).

## Stop hook does not fire

Check all three:
1. Does the project root (or a parent directory) contain `ritual.yaml`? Projects without
   `ritual.yaml` are intentionally skipped.
2. Did the turn actually modify a `.dart` file or `pubspec.yaml`? Read-only Q&A turns and
   cancelled turns are intentionally skipped.
3. For Codex: did you trust the project and approve the hooks via `/hooks`?

## `could not start claude` / `could not start agy` / `could not start codex`

`ritual run` and `ritual task new --agent` launch the CLI configured by `runner.kind` in
`ritual.yaml`. Run `ritual doctor` to see which agent CLIs are found on `PATH`, or switch
`runner.kind` in `ritual.yaml`.

## `ritual.yaml is invalid` (exit 78)

Ritual rejects unknown keys and wrong types. Check the reported YAML path against the
[ritual.yaml reference](/reference/ritual-yaml/). Remember `version: 1` is required at the top.

## G8 `sweep` fails on a custom test binding or `GetIt` singleton

G8 runs widget tests across multiple surfaces in one isolate with `AutomatedTestWidgetsFlutterBinding`.
Reset global service locators (e.g., `GetIt.I.reset()`) in `tearDown`, or narrow `gates:` in your
task contract if a specific test suite uses an incompatible binding.
