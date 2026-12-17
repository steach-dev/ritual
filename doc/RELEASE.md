# How to release Ritual publicly

A checklist for the first public release. Writing rules: [WRITING.md](WRITING.md).

Target: `1.0.0`.

Releases after the first one run through CI: [RELEASE_PIPELINE.md](RELEASE_PIPELINE.md).

## 1. Decide

Decided on 2026-12-17.

- [x] License: MIT.
- [x] What goes public: the GitHub repository and the pub.dev package.
- [x] Version: `1.0.0`. From this release, a breaking change to the CLI, `ritual.yaml`, the
      contract format or the MCP tools needs a new major version.
- [x] Internal files (`AGENTS.md`, `progress.md`, `feature_list.json`, `eval/`, `doc/research/`,
      `doc/spikes/`): keep in the repository, leave out of the package.
- [x] Commit history: keep it, including the personal email address.
- [x] Issues and security reports: the maintainer answers. Bugs in GitHub Issues, security through
      GitHub's private vulnerability reporting.

## 2. Make the package publishable

- [x] `LICENSE`.
- [x] `pubspec.yaml`: remove `publish_to: none`, add `repository`, set the version.
- [x] `CHANGELOG.md`.
- [x] Settle the minimum SDK: `pubspec.yaml` says 3.9, the lockfile needs 3.14.
- [x] Rename `doc/` to `doc/` (pub layout convention) and fix the links.
- [x] `.pubignore` for internal files.
- [x] `dart pub publish --dry-run` with no errors or warnings. The name `ritual` was free on
      pub.dev on 2026-12-17.
      The upload then refused it as too similar to `rituals`, so the package is `ritual_cli`.

## 3. Prove a clean install

- [ ] Partly done on 2026-12-17: `activate`, `doctor`, `init` and `verify` pass under a separate home
      folder on the same machine. Still to do: on a machine or user account without this checkout: `dart pub global activate`, then
      `ritual init`, `ritual verify` and one `ritual run`. Skills, the intake skill and the stage
      MCP servers are located at run time, so this can fail where a checkout works.
- [x] CI running `./init.sh` on Linux and macOS.
- [x] Say which platforms are supported: macOS (used) and Linux (tested in CI). Windows is
      untried and probes run through `sh`.
- [x] `ritual doctor` reports missing tools (git, Claude Code, `dart_frog_cli`, `serverpod`,
      Docker), not only the SDK.

Not in this release: compiled binaries. Skill loading and the stage MCP server need a Dart
install.

## 4. Write the documentation

| Page | Type |
|---|---|
| README: what it is, what it needs, install, status, links | entry page |
| Run your first task on a small app | tutorial |
| Set up an existing project · write a contract · add probes · read a bundle | how-to |
| Commands · `ritual.yaml` · contract fields · gates · MCP tools | reference |
| About the gates · about the human-at-both-ends workflow | explanation |

- [x] README rewritten as the entry page.
- [ ] A sample `bundle.md` and what a run costs.
- [x] A safety page: Ritual runs project code, contract shell commands and containers on the
      user's machine, and spends money on the user's agent account.
- [x] `CONTRIBUTING.md`, `SECURITY.md`, issue templates.
- [x] How-to, reference and explanation pages. Two tutorials, on the site.

### llms.txt

For someone who tells their agent "set up Ritual": the agent finds the right pages instead of
guessing commands. Do not expect discovery from it; AI search crawlers mostly ignore the file.
Agents already in a Ritual project do not need it, because `ritual init` sets them up.
Format: [llmstxt.org](https://llmstxt.org/).

- [x] Write the reference pages above first. They matter more than the index.
- [x] A hand-written `llms.txt` at the repository root, about 20 lines: what Ritual is,
      how to install it, links to the tutorial, how-to and reference pages. No `llms-full.txt`,
      no generator.
- [x] A test that fails when a link in it points to a missing file.
- [ ] Give a fresh agent only the `llms.txt` link and ask it to set up a sample project. Count wrong
      commands with and without the file. Costs money: needs approval.

## 5. Back the claims

Decided on 2026-12-17: 1.0.0 ships before the eval.

- [ ] Finish feat-020 (eval) and record the keep/cut decisions. Until then, claim verification
      gates, not better results.
- [ ] Finish feat-024 (Serverpod) or label it experimental.

## 6. Publish

- [x] `./init.sh` green on the release commit; merge to `main`; tag `v1.0.0` (`3f79b75`).
- [x] `dart pub publish`: `ritual_cli` 1.0.0, 2026-12-17.
- [ ] Repeat step 3 from pub.dev. Partly done on 2026-12-17: `activate`, `init` and `verify` pass
      from an empty pub cache on the same machine, and one `ritual run` went green ($0.40). Still to
      do: another machine or account.
- [x] Transfer the package to the `steach.dev` verified publisher (2026-12-17).
