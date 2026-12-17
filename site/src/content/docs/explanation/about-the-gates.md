---
title: "About the gates"
sidebar:
  label: Gates
  order: 3
---

An agent that says "done" is reporting what it believes. A gate reports what the project's own
tools show. Ritual's rule is that if code can decide something, code decides it: a model plans,
writes and reviews, but it does not judge whether the tests passed.

## Why they run in order

Cheap checks that make later ones meaningless come first. A hand-edited generated file or a
failed code generation would fill analysis and tests with errors that have one cause. Stopping at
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
can observe, and why a person reads the bundle. Whether the gates give better results than an
agent alone is still being measured.
