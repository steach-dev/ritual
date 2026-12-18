---
title: "How to review a run"
description: "Read the evidence of a run, then merge it, send it back or resume it."
sidebar:
  label: Review a run
  order: 4
---

`ritual run` prints the path of `bundle.md`.

1. Read the title: `GREEN`, `BLOCKED` or `ABORTED`. A blocked run states why underneath.
2. Check Criteria. Each row names the test or probe that proves it. For `review` rows, check
   the behavior yourself.
3. Read Warnings and Review for reuse, style and reviewer findings.
4. Read the change in `diff.patch`, beside the bundle. Decisions shows the plan and risks.

To accept it, merge the branch:

```bash
git merge ritual/avatar
```

To send it back, add your feedback and run it again:

```bash
ritual task revise avatar "Use the existing AppAvatar widget"
ritual run avatar
```

A new run starts from the base again; it does not build on the previous attempt.

To continue a run that was interrupted:

```bash
ritual run avatar --resume
```
