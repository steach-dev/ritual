---
title: "Commands"
sidebar:
  order: 1
---

`--project <dir>` defaults to the current folder.

| Command | What it does |
|---|---|
| `ritual doctor [dir]` | Prints the detected project profile, toolchain and tools as JSON. |
| `ritual init [dir]` | Detects the project, asks questions, writes `ritual.yaml`. |
| `ritual verify` | Runs the [gates](/ritual/reference/gates/) on the current changes. |
| `ritual task new <id> "<goal>"` | Writes a draft [contract](/ritual/reference/contract/). |
| `ritual task check <id>` | Validates a contract against the project. |
| `ritual task revise <id> "<feedback>"` | Adds a note to a contract. |
| `ritual run <id>` | Carries out a task until the gates pass or a limit stops it. |
| `ritual index [dir]` | Builds or updates `.ritual/index.json`. |
| `ritual find <query>` | Searches project symbols by name. |
| `ritual context "<goal>"` | Prints the context an agent stage gets for a goal. |
| `ritual mcp` | Serves the [MCP tools](/ritual/reference/mcp-tools/) over stdio. |
| `ritual hook session-start` | Run by the Claude Code plugin when a session starts; records the current commit. |
| `ritual hook stop` | Run by the plugin when Claude finishes a turn; verifies the changes. |
| `ritual help` | Lists commands. |

## Options

| Command | Option | Default | Meaning |
|---|---|---|---|
| `verify` | `--base <ref>` | `HEAD` | Git ref the change is measured against. |
| `verify` | `--task <id>` | none | Use this contract's scope, criteria and gates. |
| `task new` | `--kind feature\|fix` | `feature` | Kind of task. |
| `task new` | `--agent` | off | Claude Code writes the contract with you. |
| `run` | `--base <ref>` | `HEAD` | Git ref the run branches from. |
| `run` | `--resume` | off | Continue the saved run. |
| `find` | `--kind <kind>` | any | Only symbols of this kind. |
| `find` | `--similar` | off | Match names made of the same words. |
| `context` | `--budget <tokens>` | `12000` | Approximate size limit. |

## Exit codes

| Code | Meaning |
|---|---|
| 0 | Success. For `verify`, no blocking gate failed. For `run`, the task is green. |
| 1 | A blocking gate failed, the run is blocked, `doctor` found problems, or `find` found nothing. |
| 64 | Wrong usage. |
| 65 | The contract is invalid. |
| 66 | A project, git ref, contract or saved run is missing. |
| 69 | `task new --agent` could not start Claude Code. |
| 73 | `task new`: the contract already exists. |
| 78 | `ritual.yaml` is invalid. |
| 130 | The run was interrupted. |

## Files

| Path | Holds |
|---|---|
| `ritual.yaml` | [Project settings](/ritual/reference/ritual-yaml/). |
| `.ritual/tasks/<id>/contract.yaml` | A task contract. |
| `.ritual/skills/` | Your own skills for agent stages. |
| `.ritual/runs/<id>/state.json` | Progress of the latest run. |
| `.ritual/runs/<id>/<number>/` | One run's bundle. |
| `.ritual/wt/` | The git worktree a run works in. |
| `.ritual/index.json` | The symbol index. |

## Examples

```bash
ritual doctor                              # what was detected, and any problems
ritual verify --base main                  # everything since main
ritual verify --task slugify               # against a contract
ritual task new avatar "Add an avatar" --agent
ritual run avatar --resume                 # continue an interrupted run
ritual find slug --kind function
ritual context "Add dark mode" --budget 6000
```

```text
$ ritual find slug
function       lib/src/greeter_base.dart:9  String slugify(String title)

$ ritual index
Indexed 5 files (0 parsed), 5 symbols → .ritual/index.json
```
