---
title: "About the gates"
description: "Why the checks run in order, count only new problems, and what a green run does not prove."
sidebar:
  label: Gates
  order: 3
---

An agent that says "done" is reporting what it believes. A gate reports what the project's own
tools show.

## Why they run in order

A check runs early when its failure would make the later results meaningless. A hand-edited
generated file or a failed code generation would fill the analyzer and test output with errors
that all have one cause. Stopping at
the first blocking failure gives a repair one problem to fix.

## Why only new problems count

Real projects carry analyzer warnings. Failing on all of them would block every task, and agents
would start fixing code nobody asked them to change. The same holds for a test that was already
failing. Ritual compares both against the base commit.

## Why some gates only warn

Formatting and `dart fix` have one right answer, so Ritual applies them. Reuse and style findings
need judgement: a similar name is not always a duplicate. They are shown for a human to decide.

## What they cannot tell you

A green run means the checks that ran have passed. It does not mean the change is what you
wanted, and a gate that was skipped proved nothing. That is why the contract asks for criteria you
can observe, and why a person reads the bundle. Whether the gates make agents better is
[not measured yet](/help/faq/#do-the-gates-make-the-agents-results-better).
