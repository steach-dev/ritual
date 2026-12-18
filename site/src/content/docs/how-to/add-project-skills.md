---
title: How to add your own skills
description: "Write a skill file that gives agents your team's judgement."
sidebar:
  label: Add your own skills
  order: 9
---

Use a skill for team judgement that no gate can check.

1. Create `.ritual/skills/api-errors.md`:

   ```markdown
   ---
   name: api-errors
   applies_when: {dependency: shelf}
   stages: [implement, repair, review]
   prevents: "Handlers that leak internal error text to clients"
   max_tokens: 300
   ---
   # API errors

   - Return the shared `ApiError` body. Never put an exception's message in a response.
   ```

2. Leave out `applies_when` to load it always. To replace a skill that ships with Ritual, give
   yours the same `name`.

3. Check it:

   ```bash
   ritual doctor
   ```

   A skill that does not parse is listed under `toolchain.problems`, with the key that is wrong.
   It is not loaded, and `ritual run` warns about it when it starts. The body must fit
   `max_tokens`, at about four characters per token.

4. Commit the file.

See the [skills reference](/reference/skills/) for each key.
