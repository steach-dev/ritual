# How to write Ritual's documentation

User-facing documentation follows [Diátaxis](https://diataxis.fr/): every page is exactly one of
four types. When a passage needs another type, link to it instead of embedding it.

## Where pages live

User pages are in `site/src/content/docs/<type>/`, one folder per type; the sidebar is built from
the folders. Internal design documents stay in `doc/`.

`get-started/` holds the overview, quickstart and install pages, and `help/` holds troubleshooting, the FAQ
and the glossary. Use `.mdx` only for a page that needs steps, tabs or cards. Quote error messages
exactly, and take command output from a real run.

- Start a page with `title` frontmatter, and no `#` heading.
- Link to another page by its site path, such as `/reference/gates/`.
- Fence commands as `bash` and their output as `text`: the site labels them, and only commands get
  a copy button.
- Build before you push, with Node 22: `cd site && npm ci && npm run build`. A broken link or
  anchor fails it.

## Pick the type

Ask two questions. Does the page guide **action** or inform **understanding**? Is the reader
**learning** or **working**?

| | Learning | Working |
|---|---|---|
| **Action** | Tutorial | How-to guide |
| **Understanding** | Explanation | Reference |

## Tutorial: a guided lesson

The reader is new and cannot yet judge what to do next.

- State the concrete goal first: "In this tutorial we will run one task on a small app."
- Give one path, in steps that each produce a visible result. Show the expected output.
- Point out what to notice. Warn about likely failures.
- No options, no digressions, no theory.

## How-to guide: steps to a goal

The reader is competent and knows what they want.

- Title it for the goal: "How to add a probe to a contract".
- Write conditional imperatives: "If the server needs a database, add a compose file."
- Leave room for judgement. Link to reference for the full option list.
- No teaching, no background, no tour of every command.

## Reference: facts to look up

The reader is working and wants to confirm something fast.

- Describe, and only describe. Mirror the product: one entry per command, gate or config key.
- Use the same pattern in every entry. State limits, errors and exit codes plainly.
- No procedures, no rationale, no persuasion.

## Explanation: why it is this way

The reader is stepping back to understand.

- Answer "why". Give the alternatives and the trade-off. Opinion is welcome.
- Title it "About …" and keep to one topic.
- No steps, no option lists.

## Voice

Written for developers who use coding agents. Based on the
[Google developer documentation style guide](https://developers.google.com/style) and the
[Microsoft Writing Style Guide](https://learn.microsoft.com/style-guide/welcome/).

- Start from the reader's problem, in their words, then show how Ritual answers it. The problem:
  an agent reports its own work as finished, and the report is often wrong. The answer: the agent
  does not grade its own work; the project's own tools do, against a list the reader wrote.
- Say the concrete thing. "A list of what the change must do", not "what done means"; "Ritual
  sends it back", not "the change is not done". Keep "done" for the agent's claim.
- Address the reader as "you". Active voice, present tense. Put the point in the first sentence.
- Name headings after what the reader does: "Write down what the change must do", not "Contracts".
- Define a term the first time a page uses it, and add it to the glossary.
- Under every example output, say how to read it: what each part means and what happened.
- One idea per sentence. Cut a word that does not change the meaning.
- Make each point once, on the page it belongs to. The problem statement lives on the home page,
  the README and `llms.txt`; other pages link to it instead of restating it.
- Avoid "X, not Y" contrasts as a habit, and stock phrases such as "seamless", "robust" or
  "under the hood". Give the specific detail instead.

## Every page

- Use the words the CLI and config files use.
- Claim only what a test or a recorded run shows. Say what is not supported.
- The README is the exception in tone, not in truth: it argues why Ritual is worth trying and may
  describe where it is going, labelled as such. No performance claim without evaluation results.
- Run every command and example before publishing it.
