---
title: Troubleshooting
description: Find your error message and what to do.
sidebar:
  order: 1
---

Search this page for the text you see. Start with `ritual doctor`.

## Starting up

### `ritual: command not found`

Pub's `bin` folder is not on your `PATH`. Add it as the `activate` output shows, usually
`$HOME/.pub-cache/bin`.

### `No pubspec.yaml: <folder>`

Run Ritual in the package folder, or pass `--project <dir>`. Exit code 66.

### `ritual.yaml is invalid:`

The next lines name each problem, for example
`colour: unknown key (expected one of: version, codegen, …)`. Fix it using the
[ritual.yaml reference](/reference/ritual-yaml/). Exit code 78.

### `<tool> is not on PATH`

`doctor` found that the project needs `git`, `dart_frog`, `serverpod` or `docker`. Install it.

## Verifying

### `git: fatal: ambiguous argument '<ref>': unknown revision`

The `--base` ref does not exist here. In CI, fetch the full history. Exit code 66.

### `generated file changed without its source`

Edit the source file and regenerate. Do not edit `*.g.dart` or `*.freezed.dart` by hand.

### `outside the task scope`

The change touched a path that `scope.allow` does not list. Revert it, or widen the scope if the
task really needs it.

### `no test named 'A1: …' in a changed test file`

Name a test after the criterion, starting with its id and a colon, in a test file the change
adds or edits. A test that was already committed before the change does not count. See
[the tutorial](/tutorial/verify-a-change/).

### Most gates say `skip`

Each skipped gate says why. Without `--task` there are no criteria, scope or probes. Sweep, style
and live need Flutter.

### `verify` passes although my committed code is broken

The default base is `HEAD`, so only uncommitted work is checked. Pass `--base main`.

## Running a task

### `Skill not loaded: .ritual/skills/<file>: <problem>`

A skill in `.ritual/skills/` does not parse, so agents run without it. Fix the key the message
names; see the [skills reference](/reference/skills/#file-format).

### `No contract at <path>`

Create it with `ritual task new <id> "<goal>"`. Exit code 66.

### `could not start claude` (or `codex`, `agy`)

Install the agent named by `runner.kind` in `ritual.yaml`, sign in, and check that its command
runs in the same shell. `ritual doctor` shows whether it is on your `PATH`.

### The run is `blocked`

The second line of the output and `bundle.md` give the reason:

| Reason | What to do |
|---|---|
| `same failure twice` | The agent cannot fix it. Read the failure; the contract or a test may be wrong. |
| `failures grew for two rounds` | Split the task into smaller ones. |
| `repair rounds used up` | Split the task, or raise `budgets.repair_rounds`. |
| `run budget spent` | Raise `budgets.run_usd` if the task is worth it. |
| `run time over … minutes` | Raise `budgets.run_minutes`. |
| `plan invalid twice` | The listed problems usually point at a scope that is too narrow. |
| `… failed twice` | The agent is failing, often from a usage limit. Read the error after the colon. |

Then add feedback and run again:

```bash
ritual task revise <id> "<feedback>"
ritual run <id>
```

## Agents and the plugin

### The `ritual` MCP server does not show up in my agent

The agent starts `ritual mcp` itself, often without your shell's `PATH`. Put the full path of
the command in the agent's config (find it with `which ritual`), and pass `--project <dir>` if
the agent does not start in your project folder.

### The checks did not run when my agent finished

The stop hook runs `ritual hook stop` only when all of these hold:

- the hook is installed: the plugin for Claude Code, or the file
  [`ritual init --agent`](/how-to/connect-your-agent/) writes for Codex, Antigravity or Cursor;
- Codex only: you approved the hooks with `/hooks`, in a project you trust;
- `ritual` is on the `PATH` that the agent sees;
- the project has a `ritual.yaml`;
- Dart files or `pubspec.yaml` changed since the session started.

If the checks still block after one repair, the hook lets the agent stop and tells you to run
`ritual verify`.

## Still stuck

[Open an issue](https://github.com/steach-dev/ritual/issues) with the command, its output and
`ritual doctor` output. Remove anything private first.
