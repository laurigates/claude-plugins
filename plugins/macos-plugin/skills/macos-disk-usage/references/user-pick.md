# Letting the User Pick Cleanup Targets

Detail for Step 4 of [SKILL.md](../SKILL.md): how to build the `AskUserQuestion`
call.

Call `AskUserQuestion` with one question per tier that has targets (`safe`, `decision`, `userdata`), each with `multiSelect: true`:

| Part | Content |
|------|---------|
| Question | The tier and its total: "Safe to clear (rebuilt on next use), up to 14 GB. Which?" |
| Option label | Target and size: `uv cache, 6.1 GB`. In the `safe` tier add "(Recommended)", because the tool cannot pre-tick; never in `decision` or `userdata` |
| Option description | The cleanup command, and what is lost (`regen` and `note` in the `suspects.tsv` row), plus "upper bound" where CoW clones apply |

- A question takes 2 to 4 options and a call takes 4 questions. Split a larger tier over the free questions, largest targets first. A tier with one target gets a second option, "Leave it".
- **Fallback:** when the tiers need more than 4 questions, or the tool is missing, print a numbered list grouped by tier (number, size, target, command) and ask for the numbers.
- A row whose command only lists or previews, holds a `<placeholder>` or reads `(review)` frees nothing. Run its listing before asking, and offer the concrete items with the command that deletes them.
