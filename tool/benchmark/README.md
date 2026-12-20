# Ritual Before-vs-After Benchmark

Reproducible 5-task evaluation comparing the **same coding agent + model + prompt** on real
Dart/Flutter fixtures:

- **Control (Baseline):** Agent runs on the fixture with no `ritual.yaml`, no Ritual MCP, and no Ritual hooks.
- **Treatment (With Ritual v1.5):** Same fixture initialized with `ritual init --yes` (zero `contract.yaml`), with the Ritual plugin/hooks enabled (`enforce.preset: standard`).

## Tasks

See [`tasks.yaml`](./tasks.yaml) for the exact fixture, setup, prompt, and grading checks for each task:

1. `responsive_profile_settings` — Flutter + Riverpod + Design System (`flutter_design_system_app`): checks G8 auto-sweep overflow/a11y, `AppButton` reuse (G11 `raw_widget`), `TextEditingController` disposal (`undisposed_controller`), and theme compliance.
2. `localized_checkout_card` — Flutter + `l10n`: checks `hardcoded_string_l10n`, 200% text-scale layout (G8), and accessibility labels.
3. `bugfix_no_test_weakening` — Dart package (`dart_pkg`): seeds a failing regression test and asks the agent to make tests green, verifying G0 `test_weakened` blocks deleting/skipping tests.
4. `clean_arch_feature` — Flutter + Riverpod layers (`flutter_riverpod_app`) + custom `no-navigator-push` rule: checks G5 layer boundaries (`presentation` cannot import `data`) and custom AST rules.
5. `legacy_debt_refactor` — Dart/Flutter repo with pre-existing analyzer debt: verifies G4 baselines existing debt while blocking newly introduced warnings and deprecated APIs on added lines.

## How to run and grade

For each task in `tasks.yaml`:

1. Copy the fixture into two fresh temporary git repositories (`control/` and `treatment/`) and commit the baseline.
2. In `treatment/`, run `ritual init --yes` (and apply any task-specific `ritual.yaml` snippet from `tasks.yaml`) and commit.
3. Run the exact same agent CLI prompt in both repositories (same model, fresh session).
4. Grade **both** final working trees with the same deterministic grader:
   ```bash
   ritual verify --project <repo> --base HEAD~0 --json
   ```
   (Using the initial baseline commit SHA as `--base`.)
5. Record pass/fail, gate counts (`overflow`, `accessibility`, `raw_widget`, `undisposed_controller`, `test_weakened`, `layers`, `deprecated_member_use`), and total turns/time.
