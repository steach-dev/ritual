---
name: ritual-verify
description: Run Ritual's checks on a Dart or Flutter change before calling it done. Use after editing Dart code in a project with a ritual.yaml, or when the user asks to verify, check or gate a change.
---

# Verify with Ritual

Do not report a Dart or Flutter change as done until the checks have run.

1. Call `ritual_verify`. Pass `base` if you committed during this task: the default, `HEAD`,
   only sees uncommitted work. Pass `task_id` if the task has a contract.
2. If it ends in `BLOCKED`, fix what the failing gate reports and call it again. Fix the cause:
   never delete or weaken a test, widen a contract's scope or edit a generated file to get past
   a gate.
3. If the same failure comes back twice, stop and show the user the output.
4. Report the result plainly. Name the gates that were skipped, because they proved nothing, and
   any warnings from `reuse` or `style`.

Without the `ritual_verify` tool, run `ritual verify` in the project folder. If the `ritual`
command is missing, tell the user to install Dart and run `dart pub global activate` on a Ritual
checkout, then restart Claude Code. Do not claim the checks ran.
