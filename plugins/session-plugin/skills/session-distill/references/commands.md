# session-distill — Command Forms

## Agentic Optimizations

`${CLAUDE_SKILL_DIR}` and `${CLAUDE_SESSION_ID}` are filled in only when
SKILL.md loads, not in this file. Take the script path and session id from the
commands SKILL.md shows.

| Context | Command |
|---------|---------|
| Distill collector (recipe candidates + hot files + process groupings) | `bash "${CLAUDE_SKILL_DIR}/../../scripts/distill-survey.sh" --session-id "${CLAUDE_SESSION_ID}"` |
| Distill qualify signal (counts only) | `bash "${CLAUDE_SKILL_DIR}/../../scripts/distill-survey.sh" --session-id "${CLAUDE_SESSION_ID}" --summary` |
| Coverage-gap register (what is already recorded) | `bash "${CLAUDE_SKILL_DIR}/../../scripts/coverage-gap-register.sh" --list` |
| Session diff summary | `git log --stat --oneline --max-count=10` |
| Recent commits | `git log --oneline --max-count=20` |
| List justfile recipes | `just --list` |
| Dump justfile as JSON | `just --dump --dump-format json` |
| Find rules | Glob `.claude/rules/*.md` |
| Batch-read all rules | Glob then Read all results in one response |
