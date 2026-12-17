# Design: Ritual documentation site

Status: approved, step 1 built · 2026-12-17

## 1. Summary

Publish Ritual's user documentation as an Astro Starlight site on GitHub Pages, organised by
[Diátaxis](https://diataxis.fr/). User pages move from `doc/` to `site/src/content/docs/`.
Internal design documents stay in `doc/`.

## 2. Goals and non-goals

Goals:

1. A new user gets from the home page to a first `ritual verify` without reading anything else.
2. Every page is exactly one Diátaxis type.
3. A broken link or anchor fails CI.
4. A CLI command, gate or MCP tool added without documentation fails `./init.sh`.
5. `./init.sh` keeps needing only Dart and Flutter, not Node.

Non-goals for this version: versioned docs, translations, a generated Dart API reference,
analytics, a blog, a custom theme.

## 3. What we tested

A throwaway build on 2026-12-17 with Node 22.24.0, Astro 7.5.2, Starlight 0.43.3 and
starlight-links-validator 0.27.2, using copies of the current pages.

| Question | Pages read from `../doc` | Pages in Starlight's own folder |
|---|---|---|
| Site builds | yes | yes |
| Relative `.md` links | ship broken; a small remark plugin fixes them | rewritten by hand once |
| Link checker | rejected all 7 valid rewritten links | reported exactly the 2 planted errors |
| "Last updated" date | missing | shown |
| "Edit this page" link | correct | not checked |

Also found: this machine's default Node is 18, which current Astro does not run on.

Not tested: the GitHub Pages deploy, dev-server reload, accessibility, `dart pub publish` with a
`site/` folder.

## 4. Decisions

### D1. User pages live in `site/src/content/docs/`

Reading them from `doc/` would keep links browsable on GitHub, but it loses the link checker and
the dates, and needs a plugin of our own.

Costs of moving:

- Links between pages are written as site paths (`/ritual/reference/gates/`), so they do not work
  when browsing the files on GitHub.
- A custom domain later means rewriting the `/ritual` prefix. The link checker finds every miss.
- The pub package no longer carries the user pages. `pubspec.yaml` gets a `documentation:` URL.

### D2. The site is checked by its own workflow

`./init.sh` stays Dart only. A `docs` workflow builds the site on every pull request that touches
`site/`, and deploys from `main`.

### D3. Drift between code and reference is caught in Dart

`test/docs_test.dart` already parses the `ritual.yaml` and contract examples. Add:

| Test | Bug it catches |
|---|---|
| Every command and option of `buildCli()` appears in the commands page | new flag shipped undocumented |
| Every gate name appears in the gates page | new gate undocumented |
| Every MCP tool name appears in the MCP tools page | new tool undocumented |
| Every docs URL in `README.md` and `llms.txt` maps to a page file | page renamed, links left behind |

The references stay hand-written. A generator is not worth it for five pages.

### D4. `llms.txt` links to raw Markdown

Agents read Markdown better than rendered pages, so `llms.txt` links to the raw files on `main`.
`README.md` links to the source files until the site is live (step 2), then to the site.

## 5. Information architecture

Sidebar order: Tutorial, How-to, Reference, Explanation. Each group is generated from its folder.

| URL under `/ritual/` | Type | State |
|---|---|---|
| `/` | entry | new |
| `tutorial/first-task/` | tutorial | new, needs one paid run |
| `how-to/install/` | how-to | new, from the README |
| `how-to/set-up-a-project/` | how-to | move |
| `how-to/write-a-contract/` | how-to | move |
| `how-to/add-probes/` | how-to | move |
| `how-to/read-a-bundle/` | how-to | move; already covers revise and resume |
| `how-to/use-with-claude-code/` | how-to | new |
| `how-to/enforce-layer-rules/` | how-to | new |
| `how-to/check-before-you-run/` | how-to | new, from "Before you run" in `safety.md` |
| `reference/commands/` | reference | move |
| `reference/ritual-yaml/` | reference | move |
| `reference/contract/` | reference | move |
| `reference/gates/` | reference | move |
| `reference/mcp-tools/` | reference | move |
| `reference/bundle/` | reference | new, with a sample `bundle.md` |
| `reference/what-ritual-runs/` | reference | the table and billing from `safety.md` |
| `explanation/about-the-gates/` | explanation | move |
| `explanation/about-human-at-both-ends/` | explanation | move |

`safety.md` mixes reference and how-to. Step 1 moves it whole to `reference/what-ritual-runs`; step 4
splits it.

A page is done when its commands have been run and their output checked, it is one type, it claims
only what a test or recorded run shows (`doc/WRITING.md`), and the site build passes.

## 6. Repository changes

| Path | Change |
|---|---|
| `site/` | new: `package.json`, lockfile, `.nvmrc` (22.24.0), `astro.config.mjs`, content |
| `site/astro.config.mjs` | `site`, `base: '/ritual'`, sidebar, `lastUpdated`, `editLink`, link checker |
| `.github/workflows/docs.yaml` | new: build on PR, deploy on `main`, full git history for dates |
| `.gitignore` | `node_modules/`, `dist/`, `.astro/` |
| `.pubignore` | the same, plus `site/` |
| `pubspec.yaml` | `documentation:` |
| `README.md`, `llms.txt` | new links; the image path |
| `test/docs_test.dart` | new paths and the D3 tests |
| `doc/WRITING.md` | page location, frontmatter, link form |
| `doc/RELEASE.md` | §4 pages; the site goes live before publishing |
| `feature_list.json` | feat-029 to feat-031 |

## 7. Rollout

| Step | Feature | Done when |
|---|---|---|
| 1 | feat-029: site with the current pages moved, D3 tests | `./init.sh` green; site build passes; a planted bad link fails it |
| 2 | feat-030: deploy | every sidebar page loads at the public URL; search returns results |
| 3 | 1.0.0 publish (existing release plan) | only after step 2 |
| 4 | feat-031: new how-to and reference pages | each page meets §5 |
| 5 | tutorial | followed once from a clean folder, output matching |

One issue and one pull request per step, except step 3.

Step 2 comes before publishing because a published version's README cannot be edited, so its
links must already work.

Rollback: disable Pages and revert the step 1 commit. No user data or released API is involved.

## 8. Risks

| Risk | Mitigation |
|---|---|
| Starlight is before 1.0 and may break on upgrade | commit the lockfile; upgrade on purpose |
| Pages go stale after code changes | D3 tests; "last updated" on each page |
| The pub package picks up `site/` | `.pubignore`, checked with `dart pub publish --dry-run` |
| Tutorial output changes with the model | show Ritual's output; mark agent text as an example |

## 9. Open questions

1. GitHub Pages address or a custom domain? Default: GitHub Pages.
2. Budget for the tutorial run? `budgets.run_usd` caps one run at 5 USD by default.
3. Enabling Pages changes repository settings and makes the site public. Needs approval at step 2.
