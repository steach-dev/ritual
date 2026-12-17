---
title: How to add your own skills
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

3. Commit the file.

A skill that does not parse is skipped **without a message**. Check that every key above is present
and that the body fits `max_tokens`, about four characters per token.

See the [skills reference](/ritual/reference/skills/) for each key.
