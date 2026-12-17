# S4 — Separating new analyzer diagnostics from pre-existing debt

**Verdict: PASS with count matching on `(file, code, message)`; line-based matching rejected.**

## Method
Copy of `fixtures/dart_pkg` with 2 baseline warnings (`unused_local_variable` in two files), then 10
seeded edits. "New" = diagnostics after the edit that the baseline doesn't account for.
- **by line**: key `(file, line, code)`.
- **by count**: multiset of `(file, code, message)`; each baseline occurrence cancels one current one.

## Evidence (`dart analyze --format=machine`)
| # | Edit | Expected new | by line | by count |
|---|---|---|---|---|
| 1 | 5 blank lines at top | 0 | 1 ✗ | 0 |
| 2 | function inserted above debt | 0 | 1 ✗ | 0 |
| 3 | debt line itself renamed | 1 | 0 ✗ | 1 |
| 4 | new error (undefined name) | 1 | 1 | 1 |
| 5 | new warning, different variable | 1 | 1 | 1 |
| 6 | identical warning duplicated in another function | 1 | 1 | 1 |
| 7 | debt line deleted | 0 | 0 | 0 |
| 8 | debt function moved to file end | 0 | 1 ✗ | 0 |
| 9 | new file with an error | 1 | 1 | 1 |
| 10 | reformatted block | 0 | 0 | 0 |
| | **correct** | | **6/10** | **10/10** |

## Decision
G4 baseline = multiset of `(file, code, message)` captured at PREPARE.
Known limits: renaming/moving a file makes its debt look new (acceptable: the agent touched it);
fixing one occurrence while adding an identical one elsewhere in the same file cancels out (rare).
