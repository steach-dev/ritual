# shout: BLOCKED

```text
same failure twice
```

**Goal:** Add shout.  
**Branch:** `ritual/shout` from `0123456` · run 1

## Criteria
| Criterion | Verified by | Evidence | Result |
|---|---|---|---|
| A1: shout uppercases its input. | unit_test | `A1: shouts` (test/shout_test.dart) | **fail** |
| A2: The CLI prints the shouted name. | probe | G9 probes | skip |
| A3: The API reads naturally. | review | reviewer | not reviewed |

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
| G6 tests | fail | 1.5 s |
| G9 probes | skip | 1.5 s |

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
| 1 | 1 | Tried trimming the input. |
| 2 | 1 | — |

### Last failure
```text
tests|test/shout_test.dart|A1: shouts
```
```text
Expected: 'HI'
  Actual: 'hi'
```

## Cost
| Stage | Outcome | Tokens in / out | Turns | USD |
|---|---|---|---|---|
| plan | completed | 1200 / 300 | 4 | 0.10 |
| implement | completed | 1200 / 300 | 4 | 0.40 |
| repair | completed | 1200 / 300 | 4 | 0.20 |

Total $0.70 · wall clock 1m 02s
