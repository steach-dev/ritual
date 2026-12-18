---
title: About contracts
description: Why you write down what the change must do, and how each point is checked.
sidebar:
  label: Contracts
  order: 2
---

Ask an agent to "add an avatar to the profile screen" and it decides for itself when the avatar
works, then tells you so. A contract takes that decision away from it. It is a short YAML file: the
results the change must produce (its criteria), the folders it may touch, and how each criterion is
checked. The agent works from it, and Ritual checks the change against it.

## Why criteria need proof

A criterion such as "the avatar works" cannot fail, so it cannot pass either. Each one has to name
how it is checked: a test, a probe that runs the program, an HTTP request, or review.

Tests are matched by name. A test called `A1: opens the picker` is the evidence for `A1`. This is
crude on purpose: it is easy to read in a diff, and it works with any test style. Only tests in
files the change touched count, because every task has an `A1`, and a test left by an earlier
task must not prove the next one.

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
[the human at both ends](/explanation/about-human-at-both-ends/#the-trade-off).
