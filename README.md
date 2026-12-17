# Ritual

**Your agent says it's done. Ritual makes it prove it.**

Ritual runs AI coding agents on Dart and Flutter tasks inside verification gates written in code.
You agree what "done" means, walk away, and come back to a branch and the evidence that it works.

## Why not just use a plain agent?

A plain agent is good at writing Dart. It is also the one grading its own work. It can forget
`build_runner`, hand-edit a `.g.dart` file, reach for an API your lockfile deprecated, rebuild a
widget you already have, or call a screen finished that overflows on a small phone.

| With a plain agent | With Ritual |
|---|---|
| "Run the tests" is a request in a prompt | Tests, analyzer and codegen are gates the agent cannot skip |
| Done means the agent stopped | Done means every blocking gate passed and each tested criterion has its test |
| It reads whatever it finds | It gets a budgeted context pack: your rules, related code, what to reuse |
| You review a diff and hope | You review a diff with gate results, decisions and cost beside it |
| A bad attempt lands in your working tree | Work stays on its own branch; nothing is merged or pushed |
| Retries until you stop it | Repair rounds, time and spend are capped |

## Built for Dart and Flutter, not for code in general

- **Your toolchain, your versions.** FVM pins, `pubspec.lock` and your lint rules are read on
  every run.
- **Screens are checked, not assumed.** Widget tests rerun across screen sizes and text scales,
  with accessibility guidelines, and the app can be launched to catch runtime errors.
- **It knows your design system.** New widgets are compared with yours, and hard-coded colours
  get flagged.
- **Full stack.** Flutter apps, Dart packages and CLIs, Shelf, Dart Frog, Jaspr and Serverpod.
- **Useful without autonomy.** `ritual verify` gates your own changes, and `ritual mcp` hands
  Ritual's tools to the agent you already use.

## How it works

```
you: goal + acceptance criteria
        │
        ▼
plan ─► implement ─► gates ──fail──► repair ─┐
                       ▲                     │
                       └─────────────────────┘
                       │ pass
                       ▼
                    review ─► branch + evidence ─► you
```

You are at both ends: you set the target and you judge the result. Code decides everything that
code can decide.

## Where it's going

- More agent runners, so the gates outlive any one vendor.
- Browser checks for web apps, not only rendered HTML.
- Published results from an open evaluation of Ritual against plain agents.

## Install

From a checkout:

```bash
dart pub global activate --source path .
ritual --help
```

## First use

In your project:

```bash
ritual doctor                       # what Ritual detects
ritual init                         # writes ritual.yaml after a few questions
ritual verify                       # run the gates on your uncommitted changes
```

To hand a task to the agent:

```bash
ritual task new avatar "Add an avatar to the profile screen" --agent
ritual run avatar
```

`--agent` asks you questions and writes the contract. Without it you get a draft to complete, and
`ritual task check avatar` validates it. `ritual run` leaves the work on the branch
`ritual/avatar` and writes `.ritual/runs/avatar/<run>/bundle.md`. It never merges or pushes.

`ritual help` lists every command.

## Status

**Experimental**, and not yet on pub.dev. Developed on macOS with Dart 3.14; Linux and Windows are
untested. Jaspr is server mode only, Serverpod support is partial, and the live launch check needs
macOS.

## Requirements

git, your project's Dart or Flutter SDK, and [Claude Code](https://claude.com/claude-code) for
autonomous runs, billed to your account. Some projects also need `dart_frog_cli`, `serverpod` or
Docker.

**Ritual executes code**: your tests, the shell commands in a task contract and your compose
services. Read a contract before you run it.

## More

- [Product requirements](docs/PRD.md) and [architecture](docs/ARCHITECTURE.md)
- [Release checklist](docs/RELEASE.md) and [how documentation is written](docs/WRITING.md)
- Contributing: [AGENTS.md](AGENTS.md). Run `./init.sh` before committing.

## License

[MIT](LICENSE)
