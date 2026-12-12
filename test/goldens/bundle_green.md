# shout: GREEN

**Goal:** Add shout.  
**Branch:** `ritual/shout` from `0123456` · run 2

## Criteria
| Criterion | Verified by | Evidence | Result |
|---|---|---|---|
| A1: shout uppercases its input. | unit_test | `A1: shouts` (test/shout_test.dart) | pass |
| A2: The CLI prints the shouted name. | probe | G9 probes | pass |
| A3: The API reads naturally. | review | reviewer | no blocking finding |

## Change

```text
 lib/src/shout.dart   | 1 +
 test/shout_test.dart | 8 ++++++++
 2 files changed, 9 insertions(+)
```

## Gates
| Gate | Result | Time |
|---|---|---|
| G0 guard | pass | 1.5 s |
| G6 tests | pass | 1.5 s |
| G9 probes | pass | 1.5 s |
| G10 reuse | warn | 1.5 s |

## Warnings

### G10 reuse

```text
lib/src/shout.dart: shout looks like slugify
```

## Review
- **note** lib/src/shout.dart:1 Consider a doc comment.

## Decisions

### Plan

1. Add shout.
2. Test it.

### Reused

- `slugify` (lib/src/slugify.dart)

### Risks

- Unicode case mapping.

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
