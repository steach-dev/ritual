---
title: How Ritual works
description: The contract, the gates, the run and the evidence, in one page.
sidebar:
  order: 1
---

Ritual takes a task from a written definition of done to a change you can review, and checks the
change with your own toolchain on the way.

## Four parts

| Part | What it is | Who produces it |
|---|---|---|
| [Contract](/ritual/explanation/contracts/) | What done means, what may change, how it is proven | you, or you with an agent |
| [Gates](/ritual/reference/gates/) | Ordered checks on the change | code |
| [Run](/ritual/explanation/the-run-loop/) | Plan, implement, check, repair, review | agents, steered by code |
| [Bundle](/ritual/reference/bundle/) | The evidence you review | code |

You appear at the start, to agree the contract, and at the end, to judge the bundle.

## The rule behind the design

If code can decide something, code decides it. A model plans, writes and reviews. It does not
decide whether the tests passed, whether a file is in scope, or when to stop retrying.

## Three ways to use it

- **Checks only.** `ritual verify` on changes you or any tool made.
- **Your agent, Ritual's tools.** [`ritual mcp`](/ritual/how-to/use-with-claude-code/) gives an
  agent project search, context and the checks.
- **Autonomous runs.** `ritual run` carries out a contract and stops when the gates pass or a
  limit is reached.

## What it is not

Ritual is not a sandbox and not a proof of correctness. See
[what the gates cannot tell you](/ritual/explanation/about-the-gates/#what-they-cannot-tell-you).
