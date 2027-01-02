---
name: zsh-gotchas
description: "Zsh expansions that rewrite a command: $VAR:word, leading =, no word splitting, `path` tied to PATH, bare `local`, extendedglob ^. Use when a zsh command gives a wrong result, dumps variables or a tool seems missing."
allowed-tools: Read
created: 2026-09-21
modified: 2027-01-02
reviewed: 2026-12-23
---

# Zsh Gotchas — Six Expansions That Rewrite Your Command

Six zsh behaviours, the first four with no bash equivalent. Each one fires on **ordinary commands**, including the one-liners an
agent runs through the Bash tool — not just on `.zsh` files — so a snippet
lifted from a bash-tested doc breaks only here.

Most of them **fail silently or misattribute**: the command runs, exits, and
reports something that looks like a real answer about the world.

| Symptom | Mechanism | Section |
|---|---|---|
| A URL/path with `$var:` hits the wrong endpoint; fast empty 404 | `$VAR:x` is a history modifier | [1](#1-varword-is-a-modifier-not-a-colon-after-a-variable) |
| A later command in a `;` chain produced no output | a word starting with `=` is a command lookup | [2](#2-a-word-starting-with--is-a-command-lookup) |
| `$2` empty after `set -- $spec`; tool prints its usage text | zsh does not word-split | [3](#3-zsh-does-not-word-split-an-unquoted-parameter) |
| `command not found` for a tool that is installed | `path` is tied to `PATH` | [4](#4-path-is-not-a-free-variable-name) |
| A function prints hundreds of `NAME=value` lines before its real output | `local $names` with `names` empty is a bare `local` | [5](#5-a-declaration-with-only-expansions-lists-every-parameter) |
| A local or remote `grep`/`sed` uses a file name as its pattern, or reports "No such file" for files in the cwd | unquoted `^…` (also `#`, `~`) is `extendedglob` syntax | [6](#6-with-extendedglob-an-unquoted--is-a-negation-glob) |

## When to Use This Skill

| Use this skill when... | Use `shell-expert` instead when... |
|---|---|
| A zsh command ran and returned a result that does not match what you typed | Writing a shell script, function, or pipeline from scratch |
| An unexpected 404, an empty positional, or a missing chunk of output from a chain | Choosing portable constructs across bash / zsh / POSIX |
| `command not found` names a tool you know is installed | Structuring error handling, `set` flags, or CLI argument parsing |

## 1. `$VAR:word` Is a Modifier, Not a Colon After a Variable

Zsh applies history-style **modifiers** directly to a bare parameter expansion:
`$f:h` (dirname), `$f:t` (basename), `$f:r`, `$f:e`, `$f:s/a/b/`, `$f:g…`. So a
URL that puts a variable straight before a colon is not the URL you wrote:

```zsh
# Wrong — `:g` is read as the start of a global-substitution modifier
curl "https://…/v1beta/models/$MODEL:generateContent"
```

A 404 that returns in under 100 ms with an empty body is the tell: a real API
404 carries a JSON error and takes a round trip.

### The fix

Brace the expansion. Braces end the parameter name, so the colon is literal:

```zsh
curl "https://…/v1beta/models/${MODEL}:generateContent"
```

Double quotes do **not** protect you — modifiers apply inside them.

### When it bites

- Gemini-style `model:method` REST paths, `host:port`, `user:group`,
  `file:line`, `scp`/`rsync` `host:path` targets — any `$var:` with a letter
  after the colon.
- Only some letters act, mostly without a message: `:generate` and `:west` are
  rewritten, `:foo` and `:8080` come out as typed. The same template works for
  some words and breaks for others, so brace it always. The letters are in
  [REFERENCE.md](REFERENCE.md#1-varword-is-a-modifier).

## 2. A Word Starting With `=` Is a Command Lookup

With `EQUALS` set (the zsh default), an unquoted word that begins with `=` is
replaced by the path of the command named after it: `=ls` becomes `/bin/ls`.
When no such command exists, the expansion is a **fatal error that aborts the
rest of the command line**, not just that word, and `;` does not contain it:

```zsh
zsh -fc 'echo a; echo ======; echo b'
# a
# zsh:1: ===== not found        ← `echo b` never runs, exit 1
```

The error names the word minus its leading `=`, which reads like a missing
command rather than a separator.

### The fix

Quote the word (`echo '======'`), or use a separator that does not start with
`=` (`echo ---`). `setopt noequals` also works but changes the shell for
everything after it.

### When it bites

- Section separators in chained diagnostics (`echo =====`, `print ==== x`).
- Arguments that start with `=`: `--flag =value`, `git log =main`, a jq or awk
  program passed unquoted.
- Mid-chain placement: everything after the bad word is lost, so the symptom is
  missing output from a later command, not an error at the one you wrote.

## 3. Zsh Does Not Word-Split an Unquoted Parameter

Bash splits an unquoted `$var` on `IFS`; zsh does not, because `SH_WORD_SPLIT`
is off by default. The whole string stays one word, so `$1` is everything and
`$2` is empty:

```zsh
# Wrong — $2 is empty, so gh runs without a PR number
for spec in "ForumViriumHelsinki/infrastructure 2379" "ForumViriumHelsinki/.github 127"; do
  set -- $spec
  gh pr view "$2" -R "$1" --json state
done
```

The tool then prints its usage text, or complains about a **flag**, which reads
as a wrong invocation rather than an empty variable.

### The fix

Force splitting with `${=var}`, or read into named variables:

```zsh
for spec in "ForumViriumHelsinki/infrastructure 2379"; do read -r repo num <<< "$spec"; gh pr view "$num" -R "$repo" --json state; done
```

Named variables are the better habit: they survive a copy into a bash script,
and they say what each field is.

### When it bites

- `set -- $line` / `set -- $spec` over space-separated records.
- `cmd $args` where `args` holds several flags. Zsh passes them as **one**
  argument; the tool reports an unknown option containing spaces.
- Splitting on something other than whitespace: `${(s:,:)csv}` in zsh, not
  `IFS=, read`.
- **Over ssh, when the remote login shell is zsh.** `ssh host '…'` hands the
  command string to the remote user's login shell, so a bash-tested
  `C="apptainer exec … colmap"; $C image_undistorter …` exits **127** there: the
  whole string is looked up as one command name. Run multi-line remote work as `ssh host bash -s <<'EOF' … EOF` (or
  `ssh host bash script.sh`), and hold a command in a shell **function**
  (`colmap() { apptainer exec … colmap "$@"; }`), never a string.

A loop that only printed usage text looks like a loop that found nothing:
control-test any negative that gates an action.

## 4. `path` Is Not a Free Variable Name

Zsh **ties `path` to `PATH`**: `path` is the array view, `PATH` the scalar view,
and writing either rewrites the other. Assigning a string to `path` therefore
destroys the search path for the rest of the shell.

The usual way in is a loop variable chosen for readability:

```zsh
# Wrong — `path` is special; PATH is destroyed on the FIRST iteration
while IFS=$'\t' read -r key title labels path; do
  gh issue create --title "$title" --body-file "$path" ...
done < list.tsv
```

Every iteration prints `command not found`, and the command that mattered never
ran.

Zsh's tied variables are a small set, and the rest are just as ordinary looking:
`path`, `cdpath`, `fpath`, `manpath`, `fignore`, `mailpath`, `module_path`,
`prompt`, `psvar`, `status`, `argv`. `path` and `fpath` are the two a script is
most likely to reach for by accident.

### The fix

Pick a name that is not tied. Any of `bodyfile`, `file`, `p`, `target` works; the
rename is the whole fix.

```zsh
while IFS=$'\t' read -r key title labels bodyfile; do gh issue create --title "$title" --body-file "$bodyfile"; done < list.tsv
```

`typeset` does not rescue you — `local path` inside a function still shadows the
tied parameter and still breaks command lookup for that function's body.

### Check whether anything actually ran

Zsh reports the missing command, not the cause. Before retrying a loop that had
side effects, check whether any happened: a retry from the top creates
duplicates.

```zsh
gh issue list --state open --limit 30 --json number,createdAt
```

## 5. A Declaration With Only Expansions Lists Every Parameter

`local`, `typeset`, `declare` and `export` print parameters when they run with
no arguments. An unquoted expansion that is empty contributes no word, so a
declaration whose arguments are all expansions turns into the bare builtin:

```zsh
# Wrong — with `names` unset this is a bare `local`
status_line() { local $names; set_colours; print "${green}ok${rst}"; }
```

The listing includes every exported API token, and the function then carries on
as if nothing happened.

Bash's bare `local` prints nothing, so a function tested under bash shows no
symptom.

### The fix

Make the statement unable to run bare. Any of these:

```zsh
local green red yellow                  # write the names out
export "$name"                          # one quoted name: empty is an error
typeset "${names[@]:?names is empty}"   # an empty list aborts
```

Quoting does not rescue a list: `"${names[@]}"` of an empty array and `"$@"`
with no arguments are zero words as well.

### When it bites

- A function that reads its variable names from a global, in a shell that has
  the function but not the global: a copy made from `typeset -f` output, a
  restored shell snapshot, a subshell after `unset`.
- `export $(grep -v '^#' .env | xargs)` when `.env` is missing or empty.
- `declare -p $name` with `name` unset prints every declaration.
- The listing goes to stdout, so it lands in transcripts, CI logs and command
  substitutions, not only on a terminal.

Where `hooks-plugin` is installed, its `bare-declaration-guard.sh` blocks an
Edit or Write that adds such a line to a shell file.

## 6. With `extendedglob`, an Unquoted `^` Is a Negation Glob

With `setopt extendedglob`, an unquoted word that starts with `^` is a glob
meaning "every file in the directory that does **not** match the rest". Regex
anchors are the usual way in: `grep ^API_KEY= file` hands `grep` the cwd's
file names instead of the pattern, because the expansion happens in the local
shell before `grep`, `sed` or `ssh` ever sees the word.

```zsh
# Wrong — ^API_KEY= expands to the local cwd's files before ssh runs
ssh host sudo grep ^API_KEY= /srv/app/app.conf | sed 's/^API_KEY=/export KEY=/' >> local.conf
```

The remote `grep` takes a local file name as its pattern. Its errors go to
stderr and the pipeline's exit status comes from `sed`, so the line is missing
without a failure.

### The fix

Quote every regex argument, and quote a remote command as one string so the
remote shell, not the local one, parses it:

```zsh
ssh host "sudo sed -n 's/^API_KEY=/export KEY=/p' /srv/app/app.conf" >> local.conf
```

### When it bites

- `extendedglob` is off in `zsh -f` and in a bare non-interactive zsh, so a
  command that worked through the Bash tool can still expand in the user's
  interactive shell, where it is on. Test with `zsh -o extendedglob -fc '…'`.
- `#` and `~` are extendedglob operators too: `x#` means "zero or more `x`",
  and `a~b` means "matches `a` but not `b`". A pattern word containing them is
  a glob.

## Verifying a Suspected Hit

Compare the word with and without the fix in a pristine shell. `zsh -f` skips rc
files, so the result is the language's behaviour and not this machine's:

```zsh
zsh -fc 'M=models/x; echo "$M:generateContent"; echo "${M}:generateContent"'
```

If the two lines differ, the expansion is the bug, not the tool you were
calling. One-line tests for sections 3, 5 and 6 are in
[REFERENCE.md](REFERENCE.md#one-line-tests).

## Additional Resources

[REFERENCE.md](REFERENCE.md) holds the dated incident behind each section, what
was concluded first, and the one-line tests.
