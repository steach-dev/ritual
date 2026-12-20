---
title: Commands
description: Every ritual command, option, exit code, and file it reads or writes.
sidebar:
  label: Commands
  order: 1
---

## Exit codes

| Code | Meaning |
|---|---|
| `0` | Success (all blocking gates passed, project healthy, or contract valid) |
| `1` | Blocking gate failed, toolchain problem, or autonomous run blocked |
| `64` | Invalid CLI usage or arguments (`EX_USAGE`) |
| `65` | Invalid contract (`EX_DATAERR`) |
| `66` | Missing project (`pubspec.yaml`), git repository, ref, or task (`EX_NOINPUT`) |
| `78` | Invalid `ritual.yaml` (`EX_CONFIG`) |
| `130` | Interrupted by `Ctrl-C` (`SIGINT`) |

---

### ritual setup

One-time global installation of Ritual on a coding agent (`antigravity`, `claude`, `codex`,
`cursor`).

```bash
ritual setup <claude|antigravity|codex|cursor> [--force] [--user-config]
```

| Option | Description |
|---|---|
| `--force` (`-f`) | Overwrite existing Ritual plugin and skill files. |
| `--user-config` | For Claude Code: write user-level skills and hooks to `~/.claude/` instead of guiding the marketplace plugin. |

For `antigravity`, writes a native plugin to `~/.gemini/config/plugins/ritual/` pinned to your
installed `ritual` executable path. Re-running `ritual setup` refreshes unmodified Ritual-managed
skills automatically while preserving hand-edited skills (unless `--force` is passed).

---

### ritual init

Detects your project (frameworks, Flutter flavors, Melos/pub workspace members, layers, design
system), writes `ritual.yaml`, updates `.gitignore`, and optionally configures project-scoped
agent files.

```bash
ritual init [--project <dir>] [--yes] [--agent <agent>]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). Also accepted as a positional argument. |
| `--yes` (`-y`) | Accept defaults without prompting (for agents and CI). Sets up no agent unless `--agent` is also passed. |
| `--agent` | Set up a coding agent in this repo (repeatable): `claude`, `antigravity`, `codex`, `cursor`. Default interactive choice is `none`. |

---

### ritual doctor

Checks the detected project profile, Dart/Flutter SDK constraints, FVM pin (only within the git
repo, ignoring global `~/.fvmrc`), `.ritual/skills/*.md` files, and available tools (`git`,
`claude`, `agy`, `codex`, `dart_frog`, `serverpod`, `docker`).

```bash
ritual doctor [--project <dir>] [--json]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |
| `--json` | Print the full profile, toolchain, and tools as JSON instead of the human-readable summary. |

---

### ritual verify

Runs the verification gates (`G0`–`G13`) on your working tree against a git ref. Read-only by
default; never calls an LLM.

```bash
ritual verify [--project <dir>] [--base <ref>] [--task <id>] [--package <name>] [--fix] [--affected] [--json] [--markdown] [--github-annotations] [--fail-on-warn]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |
| `--base` | Git ref to diff and baseline against (default `HEAD`). |
| `--task` | Task id whose `.ritual/tasks/<id>/contract.yaml` supplies scope, criteria, UI targets, probes, and gate selection. |
| `--package` | Melos or pub workspace member name or relative path to verify in isolation. |
| `--fix` | Apply `dart format` and `dart fix --apply` to changed non-generated Dart files before analysis. |
| `--affected` | Fast mode for interactive loops: run only tests affected by changes and skip cold `dart fix --dry-run` checks. |
| `--json` | Print `{blocked, summary, gates}` as JSON instead of the text gate table. |
| `--markdown` | Print a GitHub-flavored Markdown gate table and expandable digests (for PR comments and job summaries). |
| `--github-annotations` | Emit GitHub Actions `::error` / `::warning` workflow annotations on `stderr`. |
| `--fail-on-warn` | Exit `1` when any gate emits a warning, not only when a gate blocks. |

---

### ritual audit

Scans the entire codebase (independent of git diff) for pre-existing layer violations, custom
`rules:` violations, Flutter style and AST quality debt, and public `lib/` files with no covering
tests.

```bash
ritual audit [--project <dir>] [--json] [--fail-on-debt]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |
| `--json` | Print the audit report and category counts as JSON. |
| `--fail-on-debt` | Exit `1` when any debt findings are reported. |

---

### ritual mcp

Starts the Ritual stdio MCP server serving all 8 deterministic tools.

```bash
ritual mcp [--project <dir>]
```

| Option | Description |
|---|---|
| `--project` | Default project directory (default `.`). Individual tool calls may also pass `project`. |

---

### ritual index

Builds or incrementally updates `.ritual/index.json` (AST symbol index and import graph).

```bash
ritual index [--project <dir>]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |

---

### ritual find

Searches the project's symbol index by substring or by word similarity (`--similar`).

```bash
ritual find <query> [--project <dir>] [--kind <kind>] [--similar]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |
| `--kind` | Filter to one symbol kind: `class`, `widget`, `mixin`, `extension`, `extension_type`, `enum`, `function`, `typedef`, `variable`, `provider`, `token`. |
| `--similar` | Match symbols sharing words with `<query>` (`AppPrimaryButton` ~ `PrimaryButton`). |

---

### ritual context

Prints a budgeted Markdown context pack for a free-text goal.

```bash
ritual context "<goal>" [--project <dir>] [--budget <tokens>]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |
| `--budget` | Approximate token budget (default `12000`). |

---

### ritual task new

Creates `.ritual/tasks/<id>/contract.yaml` from a template, or opens an interactive agent session
with `--agent` to interview you and write a validated contract.

```bash
ritual task new <id> "<goal>" [--project <dir>] [--kind <kind>] [--agent]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |
| `--kind` | Task kind: `feature` (default), `fix`, `refactor`, or `chore`. |
| `--agent` | Launch the configured `runner.kind` agent interactively to draft and validate the contract. |

---

### ritual task check

Validates `.ritual/tasks/<id>/contract.yaml` against the project and prints every error with its
YAML path (or `valid`).

```bash
ritual task check <id> [--project <dir>]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |

---

### ritual task revise

Opens an interactive session with the configured agent to update an existing contract.

```bash
ritual task revise <id> [--project <dir>]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |

---

### ritual run

Runs a task autonomously in a per-task git worktree (`.ritual/wt/<id>` on branch `ritual/<id>`)
through Plan → Implement → Gates (`--fix`) → Repair → Review, writing `bundle.md`.

```bash
ritual run <id> [--project <dir>] [--base <ref>] [--resume]
```

| Option | Description |
|---|---|
| `--project` | Project directory (default `.`). |
| `--base` | Git ref to branch from (default `HEAD`). |
| `--resume` | Continue the last saved run of `<id>` from its last completed step. |

---

### ritual help

Prints global usage or help for a specific command (`ritual help <command>`).

---

### ritual hook session-start

Called by agent `SessionStart` hooks. Records the starting git commit and initial `.dart` /
`pubspec.yaml` fingerprint, and injects a budgeted (~500-token) project guardrails brief (active
layers, design system wrap map, custom `rules:`, enforced checks, and matching Dart/Flutter skill
pitfalls) directly into Claude Code and Antigravity. Projects without `ritual.yaml` exit `0`
silently.

---

### ritual hook stop

Called by agent `Stop` hooks. Skips silently when no `ritual.yaml` exists, when the turn was
cancelled or errored, or when no `.dart` / `pubspec.yaml` files changed since the last check.
Otherwise runs read-only `ritual verify --affected` and returns blocking failures to the agent for
one repair turn.

---

## Files Ritual reads and writes

| Path | Commit to git? | Purpose |
|---|---|---|
| `ritual.yaml` | Yes | Project config (layers, design system, sweep surfaces, budgets, runner). |
| `.ritual/tasks/<id>/contract.yaml` | Optional | Task acceptance criteria, scope, UI targets, and probes. |
| `.ritual/skills/*.md` | Yes | Project-specific skills and overrides. |
| `.ritual/index.json` | No (gitignored) | Incremental AST symbol & import cache. |
| `.ritual/runs/` | No (gitignored) | Run state and `bundle.md` evidence reports. |
| `.ritual/wt/` | No (gitignored) | Isolated per-task git worktrees (`.ritual/wt/<task>`). |
| `build/ritual/live.png` | No (gitignored) | Screenshot captured by G12 (`live`) on macOS. |
| `.agents/plugins/ritual/`, `.claude/`, `.mcp.json`, `.codex/`, `.cursor/` | Optional | Project-scoped agent setup written by `ritual init --agent`. |
