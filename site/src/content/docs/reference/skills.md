---
title: Skills
description: Shipped skills and the skill file format.
sidebar:
  order: 7
---

## Shipped skills

| Skill | Loads when the project has | Stages |
|---|---|---|
| `dart-idioms` | always | plan, implement, repair, review |
| `flutter-ui-judgment` | Flutter | plan, implement, repair, review |
| `flutter-widgets` | Flutter | implement, repair, review |
| `flutter-testing` | Flutter | plan, implement, repair |
| `codegen` | `build_runner` | plan, implement, repair |
| `riverpod-3` | `flutter_riverpod` 3.x | plan, implement, repair, review |
| `bloc-9` | `flutter_bloc` 9.x | plan, implement, repair, review |
| `go-router` | `go_router` 14 or later | plan, implement, repair, review |
| `shelf` | `shelf` | plan, implement, repair, review |
| `dart-frog` | `dart_frog` | plan, implement, repair, review |

## File format

Markdown with YAML front matter. Project skills live in `.ritual/skills/`.

| Key | Required | Meaning |
|---|---|---|
| `name` | yes | Replaces a shipped skill of the same name. |
| `stages` | yes | Any of `plan`, `implement`, `repair`, `review`. |
| `prevents` | yes | The failure the skill exists to prevent. |
| `max_tokens` | yes | A body estimated over this is rejected. |
| `applies_when.dependency` | no | Load only when the project resolves this package. |
| `applies_when.version` | no | A pub version constraint on that package, such as `^3.0.0` or `">=14.0.0"`. |
| `applies_when.flutter` | no | `true` for Flutter projects only. |

A project skill that does not parse is not loaded. `ritual doctor` lists it as a problem, and
`ritual run` prints `Skill not loaded:` with the reason when it starts.
