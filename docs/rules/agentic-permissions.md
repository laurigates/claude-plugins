# Agentic permissions: measurements and history

The rule [`.claude/rules/agentic-permissions.md`](../../.claude/rules/agentic-permissions.md)
says what to write. This page holds what was measured and the version history
that a turn does not need.

Reproduce both tables with `scripts/probe-skill-permissions.py`: it runs the
installed Claude Code against a local stub of the Messages API, so the
permission check is the real one and no login or tokens are needed. Run it after
an upgrade; it is not a CI gate.

## What a prefix grant admits

Claude Code 2.1.358, `default` mode, grant in a plugin skill's `allowed-tools`,
2026-12-24 (#3677). "Ran" means a marker program started. "Admitted" means the
permission check let the command through, but the tool was not installed or did
not reach the program in the probe.

| Grant | Form | Result |
|---|---|---|
| `Bash(find *)` | `-exec`, `-execdir`, `-ok`, `-delete`, `-fprint` | Refused |
| `Bash(find * -exec grep *)` | `find ... -exec grep a {} +` | Refused: a wildcard rule never covers these |
| `Bash(find . -name f.txt -exec grep a {} +)`, the exact command | the same command | Admitted |
| `Bash(awk *)` | `system()`, a pipe to or from a command | Refused |
| `Bash(awk *)` | `print > "file"` | Admitted, wrote the file |
| `Bash(sed *)` | the `e` command | Ran |
| `Bash(rg *)` | `--pre` | Ran |
| `Bash(tar *)` | `--checkpoint-action=exec=` | Ran |
| `Bash(gcc *)` | `-wrapper` | Ran |
| `Bash(uv pip list *)` | `--python` | Ran |
| `Bash(git fetch *)`, `git pull`, `git ls-remote` | `--upload-pack=` | Ran |
| `Bash(git rebase *)` | `--exec` | Ran |
| `Bash(git grep *)` | `-O<pager>` | Ran |
| `Bash(sort *)` | `--compress-program=` | Admitted (the input was too small to spill; the program ran in the #3677 session) |
| `Bash(npm run lint *)` | `--script-shell=` | Admitted (ran in the #3677 session) |
| `Bash(fd *)`, `rsync`, `helm template`, `kubectl get` | `-x`, `-e`, `--post-renderer`, `--kubeconfig` | Admitted, tool not installed |
| `Bash(go build *)` | `-toolexec` | Admitted, no module to build |
| `Bash(sort *)`, `curl`, `git log`, `git diff`, `git show` | `-o`, `-o`, `--output=` | Admitted, wrote the file |
| `Bash(git log *)` | `git -c core.pager=... log`, `GIT_PAGER=... git log` | Refused: the words before the subcommand do not match |
| `Bash(sort f.txt)` | `sort -o out f.txt` | Refused: an exact rule admits no other flag |

`exec_capable_grant` in `scripts/skill-shell-commands.py` also knows `git clone`,
`go test`, `go vet`, `tcpdump`, `pdflatex` and `ldd` from their documentation;
those were not run. For `kubectl` it reports every subcommand, since each takes
`--kubeconfig`. A form that only writes a file is not reported.

The list holds the routes found so far and is not complete. `git push
--receive-pack=<command>` also ran under `Bash(git push *)`; that grant is
already reported as `hazardous_grant`. `git difftool -x` and `git archive
--remote=. --exec=` ran too, and no skill grants them. Only a grant that ends in
` *` or `:*` is looked at. `uv run pytest --python x` passes the option to
pytest, so `Bash(uv run <tool> *)` is not in the class, while `uv sync` and
`uv add` are.

A tool whose job is to run project code (`npm test`, `cargo test`, `pytest`,
`make`, `just`) is outside this class: the skill grants it to run that code.

## When a Context command stops a skill from loading

Claude Code 2.1.200, 2.1.300 and 2.1.358 behaved the same for the first three
rows; the rest ran on 2.1.358 only.

| Context command | `default` | Why |
|---|---|---|
| `find ... -exec grep ...` with `Bash(find *)`, with or without `Bash(grep *)` | Does not load | permission check |
| `grep -s x present.txt missing.txt \|\| true` | Loads, prints the match | |
| `grep -s x missing.txt \|\| true` | Loads, empty | |
| `grep -s x missing.txt` | Does not load | exit 2 |
| `grep x present.txt` with no match | Loads, empty | exit 1 from grep is tolerated |
| `grep x missing.txt 2>/dev/null` | Does not load | the exit code still counts |
| `grep -s x requirements*.txt \|\| true` with no such file | Does not load | zsh `no matches found` |
| `git log --max-count=1 --format=%s \| cat` | Loads | each part is checked on its own |
| `printenv NAME \|\| true` without a `printenv` grant | Does not load | permission check |
| `grep -rs --include=*.toml x . \|\| true` with no such file | Does not load | the unquoted glob again; quote it |
| `echo "$CI"`, `echo "${ARGUMENTS}"`, `basename $(pwd)` | Does not load | a variable or substitution cannot be checked |
| `echo '$HOME'`, or `$issue` with `arguments: [issue]` | Loads | single quotes are literal; a declared argument is replaced first |
| `${CLAUDE_SKILL_DIR}`, `_PLUGIN_ROOT`, `_PLUGIN_DATA`, `_PROJECT_DIR`, `_SESSION_ID`, `_EFFORT` | Loads | replaced first; any other `${CLAUDE_*}` does not load |
| the same commands in prose, on an indented bullet, or in a fence opened with an exclamation mark | As above | the harness runs those too |
| an ellipsis span in prose | Does not load | the harness runs it |

`acceptEdits` and `dontAsk` refuse the `find -exec` line as `default` does. In
`auto` the line becomes a note asking the model to run the command first, and
`bypassPermissions` runs it. That is why 34 skills could fail in `default` mode
without a report.

## Working-directory bypass hardening

Releases 2.1.149, 2.1.271, 2.1.273, 2.1.280 and later.

The permission analyzer tracks the working directory so a command cannot quietly escape the workspace and read outside it. Two 2.1.149 fixes closed bypasses:

- **PowerShell built-in `cd` forms.** `cd..`, `cd\`, `cd~`, and bare drive switches like `X:` changed the working directory undetected, letting a later command read outside the workspace. These now register as directory changes.
- **Stale variable tracking across `cd`/`pushd`/`popd`.** The analyzer previously trusted stale values for `PWD`, `OLDPWD`, and `DIRSTACK` after a directory change, leaving a gap where a path check used the wrong working directory. The tracking is now refreshed on each `cd`/`pushd`/`popd`.

These are harness-level guards, not an airtight boundary — the same class of
bypass kept resurfacing well past 2.1.149. 2.1.271 fixed Bash commands with two
directory changes, a subshell, or a `cd`+`git` chain skipping the
`permissions.blockReadsOutsideWorkingDirectories` prompt in bypass and auto
mode; 2.1.273 fixed commands the permission checker cannot fully analyze doing
the same, plus a subshell hiding a dangerous `rm` in bypass mode. Treat
`blockReadsOutsideWorkingDirectories` as best-effort, not an airtight boundary
against adversarial input, when authoring a security-sensitive skill.

Writes through a symlinked path are judged by where they land (2.1.280):
`acceptEdits`, allow rules and auto mode no longer approve a write whose real
target is outside the tree. Since 2.1.287 a shell write through a
repo-committed symlink onto a sensitive file, or out of the working tree,
names where it lands and waits for a person. Symlinks no longer route around
read rules: `Read` denies apply to files reached through a symlink by IDE
@-mention, selection or change (2.1.289), and a project `CLAUDE.md`, rule or
`AGENTS.md` symlinked outside the working directories no longer loads under
`blockReadsOutsideWorkingDirectories` or a `Read` deny (2.1.290).

`permissions.blockWritesOutsideWorkingDirectories` (2.1.314) is the write-side
sibling: Write, Edit and NotebookEdit refuse paths outside the working
directories in every permission mode. It covers the file tools; a Bash write is
governed by the shell checks above. `--restricted` sessions no longer upload
files from outside the working directories that a Read allow rule covered
(2.1.316).

Settings-source fixes: `--setting-sources` exclusion is complete since 2.1.314
(an excluded file used to still supply auto-mode rules and saved permission
consents). Claude's file tools ask before editing the local copy of the org's
server-managed settings (2.1.314); Team/Enterprise server-managed settings apply
without an approval prompt, and a stored copy that does not verify is refused
(2.1.316).
