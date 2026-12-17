# Ritual 1.0.0

Ritual checks what an AI agent did to your Dart or Flutter project before you review it. You
agree what done means first, and review the evidence at the end.

## Install

```bash
dart pub global activate ritual_cli
cd your_project
ritual init
ritual verify
```

In Claude Code, the plugin adds the skills and MCP tools, and runs the checks when Claude finishes a change:

```
/plugin marketplace add steach-dev/ritual
/plugin install ritual@ritual
```

## What is in it

- Checks for code generation, format, analysis, layers, tests, contract criteria, screen sizes,
  probes, reuse, style and the running app. Only the ones that apply to your project run.
- Task contracts, and `ritual run` to carry one out in a separate git worktree.
- Dart, Flutter, Dart Frog and Jaspr (server mode) projects. Serverpod is experimental.

## Before you use it

- You need git and Dart 3.14. `ritual run` also needs Claude Code, billed to your account.
- It is tested on macOS and Linux. Windows has not been tried.
- Ritual runs your tests and the commands in your contracts. Read
  [what it runs](https://github.com/steach-dev/ritual/blob/main/site/src/content/docs/reference/what-ritual-runs.md).
- We have no results yet showing that it does better than an agent on its own.
