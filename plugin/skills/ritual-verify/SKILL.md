---
name: ritual-verify
description: Check a Dart or Flutter change with Ritual before calling it done. Use after editing Dart code in a project with a ritual.yaml, or when the user asks to verify, check or gate a change.
---

# Verify with Ritual

Do not report a Dart or Flutter change as done until Ritual's checks pass.

1. Before writing new code, call `ritual_conventions` and `ritual_skills` so you follow the project's
   layers, design system, and framework idioms. Call `ritual_similar` before creating a new class or
   widget.
2. When your edit is ready, call `ritual_verify`. Pass `base` if you committed during this task (the
   default, `HEAD`, checks uncommitted work). Pass `task_id` if the task has a contract.
3. If `ritual_verify` reports `BLOCKED`, fix the cause and call it again:
   - For formatting or `dart fix` issues, run `ritual verify --fix` (or `dart format` / `dart fix --apply`).
   - Never delete or weaken a test, widen a contract's scope, or hand-edit a generated file to get
     past a gate.
4. If the same failure comes back twice, stop and show the user the output.
5. Report the result plainly. Name any skipped gates and any warnings from `reuse` or `style`.

Without the `ritual_verify` tool, run `ritual verify` in the project folder. If the `ritual`
command is missing, tell the user to run `dart pub global activate ritual_cli` and restart their
agent. Do not claim the checks ran.
