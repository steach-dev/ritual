---
title: Ritual
description: Run coding agents on Dart and Flutter behind deterministic checks.
---

Ritual runs a coding agent on your Dart or Flutter project and refuses to call the task done until
your own toolchain agrees.

## Install

You need git, Dart 3.14, and your project's own Dart or Flutter SDK. Autonomous runs also need
[Claude Code](https://claude.com/claude-code), billed to your account.

Ritual is not on pub.dev yet. From a checkout of the
[repository](https://github.com/steach-dev/ritual):

```bash
dart pub global activate --source path .
```

## Check your changes

```bash
cd your_project
ritual init      # asks a few questions, writes ritual.yaml
ritual verify
```

## Where to go next

- To get something done: [set up a project](/ritual/how-to/set-up-a-project/) or
  [write a contract](/ritual/how-to/write-a-contract/).
- To look something up: [commands](/ritual/reference/commands/) and
  [gates](/ritual/reference/gates/).
- To understand why: [about the gates](/ritual/explanation/about-the-gates/).
- Before you run it: [what Ritual runs on your machine](/ritual/reference/what-ritual-runs/).
