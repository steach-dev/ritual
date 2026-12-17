---
title: "Commands"
description: Every ritual command, its options and exit codes.
sidebar:
  order: 1
tableOfContents:
  maxHeadingLevel: 3
---

Each command links to its usage, options and exit codes. `ritual help` lists them in the terminal.
Any command exits `64` when it is used wrongly.

## Setup

| Command | What it does |
|---|---|
| [`ritual init`](#ritual-init) | Detects the project, asks questions, writes `ritual.yaml`. |
| [`ritual doctor`](#ritual-doctor) | Prints the detected project profile, toolchain and tools as JSON. |
| [`ritual help`](#ritual-help) | Lists commands. |

### ritual init

Detects the project, asks questions, writes `ritual.yaml`. Every question has a default, taken on an empty answer. It does not overwrite a different `ritual.yaml` without asking.

```plaintext
ritual init [project-dir]
```

| Exit code | When |
|---|---|
| `0` | Done. |
| `66` | No project found. |
| `78` | The existing `ritual.yaml` is invalid. |

```bash
ritual init
```

### ritual doctor

Prints the detected project profile, toolchain and tools as JSON.

```plaintext
ritual doctor [project-dir]
```

| Exit code | When |
|---|---|
| `0` | The toolchain satisfies the project. |
| `1` | Something under `toolchain.problems` would stop Ritual. |
| `66` | The folder could not be read. |

```bash
ritual doctor
```

### ritual help

Lists commands, or the usage of one.

```bash
ritual help task new
```

## Tasks

| Command | What it does |
|---|---|
| [`ritual task new`](#ritual-task-new) | Writes a draft [contract](/reference/contract/). |
| [`ritual task check`](#ritual-task-check) | Validates a contract against the project. |
| [`ritual task revise`](#ritual-task-revise) | Adds a note to a contract, then checks it. |

### ritual task new

Writes a draft [contract](/reference/contract/). Ids use lowercase letters, digits and hyphens.

```plaintext
ritual task new <id> "<goal>" [--kind fix] [--agent]
```

| Option | Default | Meaning |
|---|---|---|
| `--kind feature\|fix` | `feature` | Kind of task. |
| `--agent` | off | Claude Code writes the contract with you. |
| `--project <dir>` | `.` | Project directory. |

| Exit code | When |
|---|---|
| `0` | Draft written, or the agent’s contract is valid. |
| `65` | The contract the agent wrote is invalid. |
| `66` | The agent wrote no contract. |
| `69` | `--agent` could not start Claude Code. |
| `73` | The contract already exists. |

```bash
ritual task new avatar "Add an avatar to the profile screen" --agent
```

### ritual task check

Validates a contract against the project.

```plaintext
ritual task check <id>
```

| Option | Default | Meaning |
|---|---|---|
| `--project <dir>` | `.` | Project directory. |

| Exit code | When |
|---|---|
| `0` | The contract is valid. |
| `65` | The contract is invalid. |
| `66` | No contract or project found. |
| `78` | `ritual.yaml` is invalid. |

```bash
ritual task check avatar
```

### ritual task revise

Adds a note to a contract, then checks it.

```plaintext
ritual task revise <id> "<feedback>"
```

| Option | Default | Meaning |
|---|---|---|
| `--project <dir>` | `.` | Project directory. |

| Exit code | When |
|---|---|
| `0` | Note added and the contract is valid. |
| `65` | The contract is invalid. |
| `66` | No contract or project found. |
| `78` | `ritual.yaml` is invalid. |

```bash
ritual task revise avatar "Use the existing AppAvatar widget"
```

## Verification and runs

| Command | What it does |
|---|---|
| [`ritual verify`](#ritual-verify) | Runs the [gates](/reference/gates/) on the current changes. |
| [`ritual run`](#ritual-run) | Carries out a task until the gates pass or a limit stops it. |

### ritual verify

Runs the [gates](/reference/gates/) on the current changes.

```plaintext
ritual verify [--base <ref>] [--task <id>]
```

| Option | Default | Meaning |
|---|---|---|
| `--base <ref>` | `HEAD` | Git ref the change is measured against. |
| `--task <id>` | none | Use this contract’s scope, criteria and gates. |
| `--project <dir>` | `.` | Project directory. |

| Exit code | When |
|---|---|
| `0` | No blocking gate failed. |
| `1` | A blocking gate failed. |
| `65` | The contract is invalid. |
| `66` | No project, git ref or contract found. |
| `78` | `ritual.yaml` is invalid. |

```bash
ritual verify --base main
```

### ritual run

Carries out a task until the gates pass or a limit stops it. Needs Claude Code and costs money. Limits are set under `budgets` in [`ritual.yaml`](/reference/ritual-yaml/).

```plaintext
ritual run <task> [--base <ref>] [--resume]
```

| Option | Default | Meaning |
|---|---|---|
| `--base <ref>` | `HEAD` | Git ref the run branches from. |
| `--resume` | off | Continue the saved run. |
| `--project <dir>` | `.` | Project directory. |

| Exit code | When |
|---|---|
| `0` | The task is green. |
| `1` | The run is blocked. |
| `65` | The contract is invalid. |
| `66` | No project, git ref, contract or saved run found. |
| `78` | `ritual.yaml` is invalid. |
| `130` | Interrupted. |

```bash
ritual run avatar
```

## MCP and indexing

| Command | What it does |
|---|---|
| [`ritual mcp`](#ritual-mcp) | Serves the [MCP tools](/reference/mcp-tools/) over stdio until the client disconnects. |
| [`ritual index`](#ritual-index) | Builds or updates `.ritual/index.json`. |
| [`ritual find`](#ritual-find) | Searches project symbols by name. |
| [`ritual context`](#ritual-context) | Prints the context an agent stage gets for a goal. |

### ritual mcp

Serves the [MCP tools](/reference/mcp-tools/) over stdio until the client disconnects. Your MCP client starts it; see [Use with Claude Code](/how-to/use-with-claude-code/).

```plaintext
ritual mcp [--project <dir>]
```

| Option | Default | Meaning |
|---|---|---|
| `--project <dir>` | `.` | Project directory. |

| Exit code | When |
|---|---|
| `0` | The client disconnected. |

```bash
ritual mcp
```

### ritual index

Builds or updates `.ritual/index.json`.

```plaintext
ritual index [project-dir]
```

| Exit code | When |
|---|---|
| `0` | Index written. |
| `66` | No project found. |
| `78` | `ritual.yaml` is invalid. |

```bash
ritual index
```

```text
Indexed 5 files (0 parsed), 5 symbols → .ritual/index.json
```

### ritual find

Searches project symbols by name.

```plaintext
ritual find <query> [--kind <kind>] [--similar]
```

| Option | Default | Meaning |
|---|---|---|
| `--kind <kind>` | any | Only symbols of this kind. |
| `--similar` | off | Match names made of the same words. |
| `--project <dir>` | `.` | Project directory. |

| Exit code | When |
|---|---|
| `0` | Matches printed. |
| `1` | Nothing found. |
| `66` | No project found. |
| `78` | `ritual.yaml` is invalid. |

```bash
ritual find slug --kind function
```

```text
function       lib/src/greeter_base.dart:9  String slugify(String title)
```

### ritual context

Prints the context an agent stage gets for a goal.

```plaintext
ritual context "<goal>" [--budget <tokens>]
```

| Option | Default | Meaning |
|---|---|---|
| `--budget <tokens>` | `12000` | Approximate size limit. |
| `--project <dir>` | `.` | Project directory. |

| Exit code | When |
|---|---|
| `0` | Context printed. |
| `66` | No project found. |
| `78` | `ritual.yaml` is invalid. |

```bash
ritual context "Add dark mode" --budget 6000
```

## Hooks

| Command | What it does |
|---|---|
| [`ritual hook session-start`](#ritual-hook-session-start) | Records the commit a Claude Code session starts from. |
| [`ritual hook stop`](#ritual-hook-stop) | Verifies the session’s changes when Claude finishes a turn. |

### ritual hook session-start

Records the commit a Claude Code session starts from. The [Claude Code plugin](/how-to/use-with-claude-code/) runs it with the hook event on stdin. In a project without `ritual.yaml` it does nothing.

```plaintext
ritual hook session-start
```

| Exit code | When |
|---|---|
| `0` | Always. |

### ritual hook stop

Verifies the session’s changes when Claude finishes a turn. Run by the plugin with the hook event on stdin. It acts only when Dart files or `pubspec.yaml` changed.

```plaintext
ritual hook stop
```

| Exit code | When |
|---|---|
| `0` | Passed, nothing to check, or already sent back once. |
| `2` | A blocking gate failed; the report goes back to Claude. |

## Files

| Path | Holds |
|---|---|
| `ritual.yaml` | [Project settings](/reference/ritual-yaml/). |
| `.ritual/tasks/<id>/contract.yaml` | A task contract. |
| `.ritual/skills/` | Your own skills for agent stages. |
| `.ritual/runs/<id>/state.json` | Progress of the latest run. |
| `.ritual/runs/<id>/<number>/` | One run's bundle. |
| `.ritual/wt/` | The git worktree a run works in. |
| `.ritual/index.json` | The symbol index. |
