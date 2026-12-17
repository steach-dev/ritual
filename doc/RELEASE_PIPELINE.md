# Design: publishing and versioning through CI

Status: draft for review · 2026-12-17

## 1. Summary

Merging a release pull request should be the only manual step after 1.0.0, apart from approving the
publish. release-please writes the version and changelog from commit messages, the tag it creates
starts CI, and CI publishes to pub.dev with a short-lived GitHub identity token instead of a stored
pub.dev credential.

## 2. Goals and non-goals

Goals: one version number everywhere; a changelog nobody writes by hand; nothing published that has
not passed `./init.sh` at the tagged commit; no long-lived pub.dev secret; a human approves every
publish.

Non-goals: compiled binaries, pre-release channels, maintaining old major versions, versioned docs.

## 3. Facts that shape the design

From dart.dev (automated publishing) and the release-please documentation, read on 2026-12-17:

| Fact | Consequence |
|---|---|
| The first version of a package must be published by hand. | 1.0.0 is manual. |
| pub.dev accepts automated publishing only from a tag push. | No publish on merge or by manual dispatch. |
| Tags made with `GITHUB_TOKEN` do not start other workflows. | release-please needs a GitHub App token. |
| A new package can't be published straight to a verified publisher. | Publish from a Google Account, then transfer. The transfer can't be undone. |
| pub.dev can require a named GitHub environment. | Approval can't be skipped by pushing a tag. |

From the repository:

- The package is `ritual_cli`: pub.dev refused `ritual` as too similar to `rituals`, a check it
  only runs on upload.
- The version is written in `pubspec.yaml`, `lib/src/version.dart`,
  `plugin/.claude-plugin/plugin.json` and `README.md`. A test ties only the first two.
- `main` has no protection, and there are no tags.
- Commits already follow Conventional Commits.

## 4. Versioning policy

Semantic versioning. The public surface is what a user's scripts or files depend on:

- commands, options and exit codes;
- `ritual.yaml` and `contract.yaml`;
- MCP tool names, arguments and results;
- the JSON from `ritual doctor`;
- the plugin's hooks and skills.

| Commit | Release |
|---|---|
| `fix:` | patch |
| `feat:` | minor |
| any type with `!`, or a `BREAKING CHANGE:` footer | major |
| `docs:`, `test:`, `ci:`, `chore:` alone | none |

Not public: `.ritual/` run state, the index format, `lib/src/`.

## 5. Pipeline

```text
PR ──▶ ci.yaml: ./init.sh + publish dry run
merge to main ──▶ release.yaml: release-please opens or updates the release PR
merge release PR ──▶ tag vX.Y.Z + GitHub release
tag push ──▶ publish.yaml: ./init.sh ──▶ approval ──▶ pub.dev
                        docs.yaml: deploy the site
```

| File | Trigger | Permissions |
|---|---|---|
| `.github/workflows/ci.yaml` (extend) | pull request, `main` | read |
| `.github/workflows/release.yaml` | `main` | App token: contents, pull requests, issues |
| `.github/workflows/publish.yaml` | tag `v[0-9]+.[0-9]+.[0-9]+` | `id-token: write` in the publish job only |
| `.github/workflows/docs.yaml` | tag, manual dispatch | pages |

`publish.yaml` runs `./init.sh` first. The publish job depends on it and calls
`dart-lang/setup-dart/.github/workflows/publish.yml@v1` with `environment: pub.dev`.

release-please uses `release-type: dart`, with `extra-files` for `lib/src/version.dart` and
`README.md` (marker comments) and `plugin.json` (JSON path). A test keeps all four equal, so a
missed file fails CI on the release PR.

## 6. Decisions

**D1. release-please.** It works from the commit history we already write and leaves a pull request
to review. A release script run by hand needs no token but depends on one machine and on memory.

**D2. A GitHub App token.** Short-lived and not tied to a person. A personal access token is
quicker to set up but expires and carries one person's rights.

**D3. Deploy docs on release, not on merge.** `main` can be ahead of pub.dev, and the site must
describe what users can install. Manual dispatch covers urgent wording fixes. This replaces D2 in
`doc/DOCS_SITE.md`.

**D4. Third-party actions are pinned to a commit SHA** in the two workflows that can publish or
write to the repository. The pub.dev reusable workflow stays on `@v1`, as dart.dev documents it.

## 7. Security

| Threat | Control |
|---|---|
| Someone with push access publishes by pushing a tag | tag ruleset for `v*`; pub.dev requires the `pub.dev` environment; the environment requires a reviewer |
| Unreviewed code reaches `main` | branch protection: pull request and green CI |
| A stolen secret publishes | no pub.dev secret exists; the App is limited to this repository, `main` is protected, and publishing still needs approval |
| A compromised action | D4 |

## 8. Rollout

| Step | Work | Who | Done when |
|---|---|---|---|
| 0 | Merge PR #11 after resolving its conflict in the commands reference | agent, then you | `main` green |
| 1 | Publish dry run and four-file version test in CI | agent | a mismatched version fails CI |
| 2 | Finish the release checklist: clean install on another account, platform statement | you, agent | `doc/RELEASE.md` §3 ticked |
| 3 | Create the `steach.dev` verified publisher on pub.dev (DNS record through Google Search Console) | you | the publisher exists |
| 3a | Tag `v1.0.0`, `dart pub publish` from the tag, then Admin → Transfer to Publisher | you | the package page shows `steach.dev` |
| 4 | On pub.dev: enable automated publishing, pattern `v{{version}}`, require environment `pub.dev` | you | setting saved |
| 5 | Create the App, environment, tag ruleset and branch protection | you, with exact steps from the agent | a test tag push is refused |
| 6 | Add `release.yaml` and `publish.yaml` | agent | a release PR appears |
| 7 | Ship 1.0.1 through the pipeline | both | published without a local command |
| 8 | Point install instructions at pub.dev (issue #6, plus the site pages) | agent | quickstart works from a clean machine |

Step 3 comes before step 6, so the first tag does not start a publish that has to fail.
release-please is seeded with version 1.0.0 in its manifest so that history before the tag is not
released again.

Docs deploy (feat-030) no longer has to come before the publish: `README.md` links to files in the
repository until the site is live.

## 9. Failure and recovery

- Publish job fails before upload: fix on `main` and release the next patch. Do not move a tag.
- A bad version is out: publish a fixed patch. Retract on pub.dev as well if new users must not get
  the bad one; retraction is possible for seven days after publishing and does not delete the version.
- release-please proposes the wrong version: add a `Release-As: x.y.z` footer to a commit.

## 10. Not yet verified

- Which files `release-type: dart` updates on its own.
- That the reusable publish workflow runs with a Dart SDK of at least 3.14.
- How Claude Code picks up a new plugin version. The marketplace reads `main`, so plugin changes may
  reach users before a release.

## 11. Decisions on the open questions (2026-12-17)

- Publisher: `steach.dev`, a verified publisher.
- 1.0.0 ships now, before the eval results (feat-020).

- release-please with a GitHub App.

## 12. One-time setup

1. pub.dev → `ritual_cli` → Admin → Automated publishing: repository `steach-dev/ritual`, tag
   pattern `v{{version}}`, require environment `pub.dev`.
2. GitHub → organization settings → Developer settings → GitHub Apps → New: no webhook; repository
   permissions Contents, Issues and Pull requests (read and write). Install it on `ritual` only.
3. In the repository's Actions settings, add variable `RELEASE_APP_CLIENT_ID` and secret
   `RELEASE_APP_PRIVATE_KEY`.
4. Environment `pub.dev`: required reviewer, deployments limited to tags `v*`.
5. Tag ruleset for `v*` (bypass: organization admins and the App) and protection for `main`.

macOS runs in `ci-macos.yaml` and is cancelled if no runner has picked it up in 5 minutes. Merging
and publishing depend on the Linux job only, so read the macOS result when it matters.
