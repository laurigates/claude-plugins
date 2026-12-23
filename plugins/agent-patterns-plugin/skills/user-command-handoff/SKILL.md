---
name: user-command-handoff
description: Print shell commands for the user to run as one pasteable line, chained with &&, checks first and destructive steps last. Use when telling the user to run two or more commands themselves.
user-invocable: false
allowed-tools: Read
created: 2026-12-23
modified: 2026-12-23
reviewed: 2026-12-23
---

# User Command Handoff

Commands the user has to run themselves go in **one code block holding one line,
chained with `&&`**. The user pastes it once, and the first failure stops the rest.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| The user must run two or more commands: a blocked hook, `sudo`, a sign-in, a force push | The agent can run them itself; run them |
| A skill, script or report prints next steps as commands | The check needs logic, a control or a verdict read back → `agent-patterns-plugin:local-run-handoff` |

## Why one line

A block of several lines pasted into a terminal runs each line whatever the one
before it returned. In a terminal without bracketed paste, a command that reads
from the terminal (`sudo`, `ssh`, a `[y/N]` prompt) also takes the lines pasted after
it as its input. In a chain the prompt gets the user's answer, and a failure ends it.

## Order the chain

1. **Go to the right place**: `cd <absolute path>`.
2. **Guard**: a command that fails when the premise is wrong.
3. **Do the work**, each step after the step it depends on.
4. **Destructive or irreversible step**, only after the step that makes it safe
   (backup before delete). Pin a force push to the remote commit you read,
   `--force-with-lease=<branch>:<sha>`: a fetch earlier in the chain makes the
   bare form accept commits nobody has looked at.
5. **Show the result** with one command whose output says it worked.

```sh
cd /path/to/repo && git fetch origin main && git merge-base --is-ancestor origin/main feat/x && git push --force-with-lease=feat/x:9f8e7d6c origin feat/x && git status -sb
```

## Rules

| Rule | Reason |
|---|---|
| Join with `&&`, not `;`, `&` or a new line | Those run the next step after a failure |
| No `\` line continuations | A space after the `\` ends the command there, and the rest runs on its own |
| No `# comment` in the block | Interactive zsh passes `#` and the words after it to the command as arguments |
| Fill in every value; leave no `<placeholder>` | The shell reads `<` and `>` as redirections. If only the user knows a value, say so above the block |
| Do not rely on the left side of a pipe | `a \| b && c` tests only `b`; run `a` as its own step first |
| `\|\|` only inside `{ …; }` | `a \|\| b && c` runs `c` after either one |
| Keep secrets out of the line | It lands in shell history; use the store's exec wrapper or a prompt |
| Reboot, log out and `exec` go last | Nothing after them runs |

State in one sentence before the block what it does, and name the step that
cannot be undone.

## When one line does not fit

| Situation | Do this |
|---|---|
| Loops, conditionals or more than about five steps | Write a script file and hand over the one line that runs it (`agent-patterns-plugin:local-run-handoff`) |
| The user must look at something between two steps | Two blocks, with the decision written between them |
| A reboot or new login falls between steps | One block before it and one after |
| Windows PowerShell 5.1 | It has no `&&`; give a script file, or have the user run PowerShell 7 |

## Related

- `agent-patterns-plugin:local-run-handoff` — a bundle with a control and a verdict the agent reads back
- `agent-patterns-plugin:browser-secret-handoff` — moving a token without printing it
