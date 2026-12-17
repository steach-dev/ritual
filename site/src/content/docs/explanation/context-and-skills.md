---
title: About context and skills
description: What an agent is told during a run, and why it is kept small.
sidebar:
  label: Context and skills
  order: 5
---

Ritual gives each step a fresh session, so nothing read in an earlier step carries over. It builds
what the step is told from your project.

## The context pack

Before planning and implementing, Ritual assembles, from its own index of your code:

1. the goal;
2. your rules: generated files, layers, design system, and your agent instruction file;
3. related files;
4. the APIs those files use;
5. existing symbols to reuse.

No model is involved, so the same project and goal give the same pack. It is trimmed from the
bottom to a budget, so reuse hints go first and the goal is never dropped. You can read it with
`ritual context "<goal>"`.

The index reads names and imports, not meaning. A related file with unrelated wording can be
missed.

## Skills

A [skill](/ritual/reference/skills/) is a short note on judgement that code cannot check, such as
how to write a Riverpod notifier. It loads only when your project uses that package, and only into
the steps that need it. Each one has to name the failure it exists to prevent.

Anything a gate can check does not belong in a skill.
