---
title: About contracts
description: Why Ritual asks you to write down what done means.
sidebar:
  label: Contracts
  order: 2
---

A contract is a short YAML file: acceptance criteria, the folders the task may change, and how each
criterion is proven. It is the only thing the agent and the gates have to agree on.

## Why criteria need proof

A criterion such as "the avatar works" cannot fail, so it cannot pass either. Each one has to name
how it is checked: a test, a probe that runs the program, an HTTP request, or review.

Tests are matched by name. A test called `A1: opens the picker` is the evidence for `A1`. This is
crude on purpose: it is easy to read in a diff, and it works with any test style.

## Why review is limited

`review` is for what no test can judge, such as naming or readability. At most a third of the
criteria may use it. Without that limit, the easiest contract to write is one where a model judges
its own work.

## Why scope is explicit

`scope.allow` lists the paths the task may touch. A change outside them fails the first gate. It
keeps a small task from turning into a rewrite, and it keeps the diff small enough to read.

## When the result is wrong

If the result is not what you meant, look at the contract first. Add a note with
`ritual task revise`, or edit the criteria. For when a contract is worth writing at all, see
[the human at both ends](/ritual/explanation/about-human-at-both-ends/#the-trade-off).
