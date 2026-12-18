---
title: FAQ
description: "Cost, safety, file changes, CI and which agents work."
sidebar:
  order: 2
---

### Does it cost anything?

`init`, `doctor`, `verify`, `find`, `context` and `mcp` call no model. `run` and `task new --agent`
start your agent (Claude Code, Codex or Antigravity), billed to your account. With Claude Code,
`budgets.run_usd` caps one run at 5 USD by default; the others do not report cost, so
`budgets.run_minutes` is their only limit. `task new --agent` is an ordinary agent session with no
Ritual cap; end it when you want.

### Does it change my files?

`verify` runs `dart format` and `dart fix` on changed files. `run` works in a separate worktree and
never merges or pushes. `init` writes `ritual.yaml` and adds runtime paths to `.gitignore`.

### Is it safe to run on any repository?

No. It runs the project's tests and commands with your permissions. See
[what Ritual runs](/reference/what-ritual-runs/).

### Does it replace CI?

No. It can [run in CI](/how-to/run-in-ci/), and it adds checks on the change itself.

### Do the gates make the agent's results better?

That is still being measured, so there are no performance numbers to quote. What the gates do is
show what was checked and what was not.

### Which agents work?

Claude Code, Codex, Antigravity and Cursor get Ritual's tools and the checks when they stop;
`ritual run` can drive Claude Code, Codex or Antigravity. Any other agent can run
`ritual verify` or use the [MCP tools](/reference/mcp-tools/). See
[connect your agent](/how-to/connect-your-agent/).

### My project has old analyzer warnings or failing tests. Will they block me?

No. Findings and test failures that already exist on the base commit do not block.
