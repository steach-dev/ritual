---
title: Run bundle
description: The files a run leaves for review.
sidebar:
  order: 5
---

`ritual run` writes `.ritual/runs/<task>/<number>/`.

| File | Holds |
|---|---|
| `bundle.md` | The summary below |
| `diff.patch` | The whole change against the base |
| `plan.json` | The accepted plan |
| `findings.json` | Review findings |
| `stages.json` | Outcome, tokens and cost of each agent stage |

If the live gate took a screenshot, it is copied here too.

## `bundle.md`

An example, shortened from Ritual's test suite:

```markdown
# shout: GREEN

**Goal:** Add shout.
**Branch:** `ritual/shout` from `0123456` · run 2

## Criteria
| Criterion | Verified by | Evidence | Result |
|---|---|---|---|
| A1: shout uppercases its input. | unit_test | `A1: shouts` (test/shout_test.dart) | pass |
| A2: The CLI prints the shouted name. | probe | G9 probes | pass |
| A3: The API reads naturally. | review | reviewer | no blocking finding |

## Gates
| Gate | Result | Time |
|---|---|---|
| G0 guard | pass | 1.5 s |
| G6 tests | pass | 1.5 s |
| G9 probes | pass | 1.5 s |
| G10 reuse | warn | 1.5 s |

## Repair rounds
| Round | Failures | Repair summary |
|---|---|---|
| 1 | 1 | Uppercased with toUpperCase. |

## Cost
| Stage | Outcome | Tokens in / out | Turns | USD |
|---|---|---|---|---|
| plan | completed | 1200 / 300 | 4 | 0.10 |
| implement | completed | 1200 / 300 | 4 | 0.40 |
| repair | completed | 1200 / 300 | 4 | 0.20 |
| review | completed | 1200 / 300 | 4 | 0.10 |

Total $0.80 · wall clock 3m 07s
```

The numbers are test data, not a measured cost. A full bundle also has Change, Warnings, Review and
Decisions sections.

## Status

| Title | Meaning |
|---|---|
| `GREEN` | Gates passed, review done, change committed |
| `BLOCKED` | A limit stopped the run; the reason is under the title |
| `ABORTED` | You interrupted it |
