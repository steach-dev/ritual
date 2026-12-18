---
title: Glossary
description: "The terms Ritual uses, each in one line."
sidebar:
  order: 3
---

| Term | Meaning |
|---|---|
| Affected tests | The test files a change edits, and the tests of the code files it edits. The tests gate runs them before the whole suite. |
| Base | The commit a change is compared with. `HEAD`, your last commit, by default. |
| Blocking gate | A gate whose failure stops the later ones and fails the result. |
| Bundle | The folder of evidence a run leaves. |
| Context pack | The project facts given to an agent step. |
| Contract | The task's criteria, scope and proof, in `contract.yaml`. |
| Criterion | One observable result the task must produce. |
| Gate | One check on a change, such as running the tests. Ritual runs thirteen, G0 to G12, in order. |
| Golden test | A Flutter widget test that compares a screen with a saved image of it. |
| Probe | A command or HTTP request that proves a criterion. |
| Repair round | One attempt to fix failing gates. |
| Scope | The folders a task may change, listed in its contract under `scope.allow`. |
| Skill | A short note on judgement, loaded into agent steps. |
| Stage | One agent session: plan, implement, repair or review. |
| Surface | A screen size and text scale the sweep gate tests on, such as `360x640@2.0`: 360×640 with text at 200%. |
| Sweep | Rerunning widget tests across screen sizes and text scales. |
| UI target | A widget the contract names under `ui_targets`; the sweep and live gates check its screens. |
| Worktree | A second checkout where a run works, at `.ritual/wt`. |
