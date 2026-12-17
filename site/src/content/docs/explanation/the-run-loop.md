---
title: About the run loop
description: What ritual run does between your contract and your review.
sidebar:
  label: The run loop
  order: 4
---

`ritual run` is a fixed sequence that code walks through. Agents do the work inside a step; they do
not choose the next one.

```text
plan ─▶ implement ─▶ gates ─▶ review ─▶ commit
                      ▲  │       │
                      │  ▼       │ blocking finding
                      repair ◀───┘
```

## The steps

| Step | What happens | May edit files |
|---|---|---|
| Plan | An agent lists files, reused symbols and tests. Code rejects a plan that leaves the scope, names a symbol that does not exist, or skips a test for a criterion. | no |
| Implement | An agent carries out the plan. | yes |
| Gates | Ritual runs the [gates](/ritual/reference/gates/). | the format and fix gates only |
| Repair | An agent gets the failing output and the diff, and fixes those failures. | yes |
| Review | Once the gates pass, an agent judges the change against the contract. A blocking finding causes one repair round. | no |
| Commit | One commit on `ritual/<task>`. | |

Each agent step starts a fresh session with only what it needs. No stage can use git, the web or
sub-agents.

## Why it stops

Retrying without progress only spends money, so code ends the run as blocked when:

- the same failures come back;
- failures grow for two rounds in a row;
- the repair rounds, run time or budget are used up;
- the plan is rejected twice, or a stage crashes twice.

The limits are set in [ritual.yaml](/ritual/reference/ritual-yaml/).

## Where the work happens

A run uses a git worktree at `.ritual/wt` on the branch `ritual/<task>`. Your checkout keeps its
files, and Ritual never merges or pushes.

A new run of the same task resets that branch to the base commit. Merge or rename the branch first
if you want to keep the earlier attempt. `--resume` continues a saved run instead.
