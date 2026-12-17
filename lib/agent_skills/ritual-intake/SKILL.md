---
name: ritual-intake
description: Turn a goal for this Dart or Flutter project into a locked Ritual task contract (.ritual/tasks/<id>/contract.yaml) that `ritual run` can execute unattended. Use when the user wants Ritual to build, fix or change something, or mentions a Ritual task, intake or contract.
---

# Ritual intake

You write the task contract Ritual runs unattended. After this conversation the human is out until
the review, so the contract must say everything: what done means, and how code proves it. Do not
write or change project code.

## Steps

1. **Name it.** Pick a task id (lowercase letters, digits, hyphens, e.g. `profile-avatar-upload`)
   and a kind: `feature` or `fix`.
2. **Read the project.** Call `ritual_context` with the goal and `ritual_conventions`. Use
   `ritual_find` / `ritual_similar` to name real files, folders and widgets.
3. **Draft the contract** in the format below.
4. **Ask once.** Send the user one numbered batch of at most five questions covering edge cases
   and choices the goal leaves open (empty and error states, limits, which screen, what must not
   change). Give your proposed answer with each, so "ok" accepts them all. Then wait. This is the
   only question batch. Fold the answers in; anything left unanswered keeps your proposal.
5. **Check until valid.** Call `ritual_contract_check` with the full YAML text. Fix every problem
   it reports and call it again, until it answers `valid`. Do not ask the user again for problems
   you can fix yourself.
6. **Lock it.** Write the YAML to `.ritual/tasks/<id>/contract.yaml`, show it, and tell the user
   to start the run with `ritual run <id>`.

## Contract format

```yaml
id: profile-avatar-upload
kind: feature                 # feature | fix
goal: Users can change their avatar from the profile screen.
acceptance:
  - id: A1
    text: Tapping the avatar opens the image picker; on pick, the new avatar shows without restart.
    verify: widget_test       # widget_test | unit_test | probe | http_probe | review
  - id: A2
    text: Upload failure shows a SnackBar with a retry action.
    verify: widget_test
scope:
  allow: ["lib/features/profile/**", "test/features/profile/**"]
  deny_new_dependencies: true
ui_targets: [ProfileScreen, {new: AvatarPicker}]   # Flutter only; {new: X} = created by the task
probes: []        # CLIs: [{run: "dart run bin/x.dart --help", criterion: A3, exit: 0, stdout_contains: "Usage"}]
http_probes: []   # servers: [{criterion: A1, method: POST, path: /todos, json: {title: x}, expect: {status: 201, json_subset: {title: x}}}]; pages: expect: {status: 200, body_contains: "Hello"}
```

## Rules for good criteria

- One observable behavior per criterion, phrased so a test can fail on it.
- Prefer `widget_test` (Flutter UI) and `unit_test` (logic). Use `probe` for CLI output and
  `http_probe` for server endpoints; each needs a probe entry naming the criterion.
- `review` is for what no test can judge (naming, readability); at most a third of the criteria.
- Scope: the smallest globs that hold the change and its tests. Their folders must exist.
- Keep `deny_new_dependencies: true` unless the user agreed to a new package.
