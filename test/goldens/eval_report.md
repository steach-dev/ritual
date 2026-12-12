# Ritual eval report

2 tasks · 2 seed(s) · 12 runs · $6.00 spent

## PRD targets (B against A)
| Metric | Target | B | Result |
|---|---|---|---|
| Hidden-acceptance pass rate | ≥ A + 20 points | 75% vs 25% (+50) | met |
| False-green rate | ≤ 5% | 25% | **not met** |
| Zero-touch completion | ≥ 60% | 100% | met |
| Tokens per successful task | ≤ A (12000) | 1333 | met |
| Median files touched / reference | ≤ 1.5× | 1.00 | met |

## Arms
| Arm | Runs | pass@1 | pass^k | False-green | Zero-touch | Tokens/success | USD | Median s | Repairs | Files ratio | Dupes | Deprecations | Layer violations |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| A plain agent, one session, told to run the tests | 4 | 25% | 0% | n/a | n/a | 12000 | 2.00 | 60 | 0.0 | 2.00 | 0 | 0 | 0 |
| B Ritual, full run | 4 | 75% | 50% | 25% | 100% | 1333 | 2.00 | 60 | 1.0 | 1.00 | 0 | 0 | 0 |
| C3 Ritual without the reuse gate | 4 | 75% | 50% | 25% | 100% | 1333 | 2.00 | 60 | 1.0 | 1.00 | 4 | 0 | 0 |

## pass@1 by category
| Category | A | B | C3 |
|---|---|---|---|
| feature | 50% | 100% | 100% |
| fix | 0% | 50% | 50% |
| reuse_trap | n/a | n/a | n/a |
| codegen | n/a | n/a | n/a |
| deprecation_trap | n/a | n/a | n/a |
| overflow_trap | n/a | n/a | n/a |

## Ablations (each against B)
| Removed | Arm | Δ pass@1 | Δ own metric | Suggestion |
|---|---|---|---|---|
| reuse gate | C3 | +0 | duplicates 4 vs 0 | keep |

Suggestions are mechanical; record the decision in docs/PLAN.md with the run id.