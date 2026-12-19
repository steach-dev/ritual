---
title: Reading bundle.md
description: Structure of .ritual/runs/<task>/<n>/bundle.md and how to review an autonomous run.
sidebar:
  label: bundle.md
  order: 6
---

Every `ritual run <task>` writes an evidence bundle at `.ritual/runs/<task>/<n>/bundle.md`
(alongside `state.json` and `diff.patch`). Read `bundle.md` before merging `ritual/<task>`.

## What to check in order

1. **Verdict & status (`green`, `blocked`, `aborted`):** if `blocked`, the reason line names the
   breaker (failing gate, repair limit, budget, or repeated failure).
2. **Acceptance criteria:** verify every `unit_test` / `widget_test` / `probe` criterion links to
   a passing test or probe, and inspect any `review` criteria yourself.
3. **Gates:** scan for `warn` (`reuse`, `style`) and `skip` (a skipped gate proved nothing).
4. **Reviewer findings:** read any non-blocking findings or trade-offs flagged by the review stage.
5. **Diff & branch:** inspect the full branch diff (`git diff HEAD..ritual/<task>`) and merge or
   discard it yourself.

## Example `bundle.md`

```markdown
# Verification bundle — initials (run 1)

**Status:** `green` · **Branch:** `ritual/initials` · **Base:** `4c91f2a`

## Acceptance criteria

| ID | Criterion | Verification | Evidence |
|---|---|---|---|
| A1 | Two-word name "Ada Lovelace" returns "AL" | `unit_test` | `test/initials_test.dart`: `A1: two words return both initials` (pass) |
| A2 | Single-word name "Ada" returns "A" | `unit_test` | `test/initials_test.dart`: `A2: single word returns one initial` (pass) |
| A3 | Empty or whitespace-only input returns "" | `unit_test` | `test/initials_test.dart`: `A3: empty input returns empty string` (pass) |

## Gates

| # | Gate | Verdict | Time |
|---|---|---|---|
| G0 | `guard` | pass | 0.1 s |
| G4 | `analyze` | pass | 2.4 s |
| G6 | `tests` | pass | 1.9 s |
| G7 | `contract` | pass | 0.0 s |
| G10 | `reuse` | pass | 0.1 s |

## Review findings

No blocking findings.

## Diff

`lib/src/initials.dart | 14 ++++++++++++++`
`test/initials_test.dart | 22 ++++++++++++++++++++++`

## Usage

| Stage | Outcome | Turns | Input / Output tokens | Cost |
|---|---|---|---|---|
| plan | completed | 3 | 11,420 / 610 | $0.06 |
| implement | completed | 5 | 14,890 / 1,180 | $0.11 |
| review | completed | 2 | 8,310 / 420 | $0.05 |
```

If a run was `blocked` or `aborted`, you can resume from the last finished step with
`ritual run <task> --resume`, or start clean from the base commit with `ritual run <task>`.
