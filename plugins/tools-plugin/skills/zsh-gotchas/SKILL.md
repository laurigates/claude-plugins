---
name: zsh-gotchas
description: "Zsh expansions that rewrite a command: $VAR:word, leading =, no word splitting, `path` tied to PATH, bare `local`, extendedglob ^. Use when a zsh command gives a wrong result, dumps variables or a tool seems missing."
allowed-tools: Read
created: 2026-09-21
modified: 2026-12-23
reviewed: 2026-12-23
---

# Zsh Gotchas — Six Expansions That Rewrite Your Command

Six zsh behaviours. The first four have no bash equivalent; the fifth is
shared with bash for `typeset`, `declare` and `export`, and is zsh's own for
`local`; the sixth needs the `extendedglob` option, which interactive setups
commonly turn on. Each one fires on **ordinary commands**, including the one-liners an
agent runs through the Bash tool — not just on `.zsh` files — so a snippet
lifted from a bash-tested doc breaks only here.

What makes them expensive is that four of the six **fail silently or
misattribute**: the command runs, exits, and reports something that looks like a
real answer about the world. The fifth is loud, and what it prints is the
environment. The first four were each diagnosed the wrong way first.

| Symptom | Mechanism | Section |
|---|---|---|
| A URL/path with `$var:` hits the wrong endpoint; fast empty 404 | `$VAR:x` is a history modifier | [1](#1-varword-is-a-modifier-not-a-colon-after-a-variable) |
| A later command in a `;` chain produced no output | a word starting with `=` is a command lookup | [2](#2-a-word-starting-with--is-a-command-lookup) |
| `$2` empty after `set -- $spec`; tool prints its usage text | zsh does not word-split | [3](#3-zsh-does-not-word-split-an-unquoted-parameter) |
| `command not found` for a tool that is installed | `path` is tied to `PATH` | [4](#4-path-is-not-a-free-variable-name) |
| A function prints hundreds of `NAME=value` lines before its real output | `local $names` with `names` empty is a bare `local` | [5](#5-a-declaration-with-only-expansions-lists-every-parameter) |
| A local or remote `grep`/`sed` uses a file name as its pattern, or reports "No such file" for files in the cwd | unquoted `^…` (also `#`, `~`) is `extendedglob` syntax | [6](#6-with-extendedglob-an-unquoted--is-a-negation-glob) |

Out of scope: zsh-vs-POSIX pattern expansion in general (glob qualifiers,
`setopt` choices in `.zsh` / `zshrc` files). Those bite when writing shell
config, not on every command, and are not covered here.

## When to Use This Skill

| Use this skill when... | Use `shell-expert` instead when... |
|---|---|
| A zsh command ran and returned a result that does not match what you typed | Writing a shell script, function, or pipeline from scratch |
| An unexpected 404, an empty positional, or a missing chunk of output from a chain | Choosing portable constructs across bash / zsh / POSIX |
| `command not found` names a tool you know is installed | Structuring error handling, `set` flags, or CLI argument parsing |
| A bash-tested snippet behaves differently once run through the Bash tool | The question is shell *style* rather than a wrong runtime result |

The split is runtime versus authoring: this skill covers six expansions that
make a correct-looking zsh command do something else, four of them silently.

## 1. `$VAR:word` Is a Modifier, Not a Colon After a Variable

Zsh applies history-style **modifiers** directly to a bare parameter expansion:
`$f:h` (dirname), `$f:t` (basename), `$f:r`, `$f:e`, `$f:s/a/b/`, `$f:g…`. So a
URL that puts a variable straight before a colon is not the URL you wrote:

```zsh
# Wrong — `:g` is read as the start of a global-substitution modifier
curl "https://…/v1beta/models/$MODEL:generateContent"
```

Observed 2026-09-05 (robocar-unified, probing a replacement Gemini model): three
requests came back `HTTP 404` in **60 ms with an empty body**, and were nearly
reported as "the new model does not support generateContent". The empty body and
the sub-100 ms turnaround were the tell — a real API 404 carries a JSON error and
takes a round trip. The same request with braces returned 200.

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
- The letters that act on a parameter are `h`, `t`, `r`, `e`, `s`, `a`, `A`,
  `l`, `u`, `q`, `Q`, `c`, `P`, and `g`, `w` or `f` when one of these follows it
  (`:generate` is `:g` + `:e`, `:west` is `:w` + `:e`). They rewrite the string
  without a message. `:s…` often fails with `bad substitution` (`:sort`), but can
  also rewrite silently: with `v=abc`, `$v:status` is `usbc`.
- Other words, and digits, are left alone: `$v:foo`, `$v:path` and `$host:8080`
  come out as typed (zsh 5.9). So the same template works for some words and
  breaks for others; brace it always.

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

Observed 2026-09-15 (claude-plugins, session-end): `survey.sh …; echo ======;
distill-survey.sh …` printed the survey, then `(eval):1: ===== not found`, and
the second collector silently never ran. The error names the word minus its
leading `=`, which reads like a missing command rather than a separator.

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

Observed 2026-09-16 (verifying three PRs after a merge): the loop printed gh's
usage text three times — *"argument required when using the --repo flag"* — and
verified nothing. The message names a **flag**, so it reads as a wrong invocation
rather than an empty variable, and the obvious next move is to rewrite the `gh`
call that was already correct.

### The fix

Force splitting with `${=var}`, or read into named variables:

```zsh
for spec in "ForumViriumHelsinki/infrastructure 2379"; do read -r repo num <<< "$spec"; gh pr view "$num" -R "$repo" --json state; done
```

Named variables are the better habit: they survive a copy into a bash script,
and they say what each field is.

### When it bites

- `set -- $line` / `set -- $spec` over a list of space-separated records — the
  natural way to unpack "repo number" or "host port" pairs.
- `cmd $args` where `args` holds several flags. Zsh passes them as **one**
  argument; the tool reports an unknown option containing spaces.
- Splitting on something other than whitespace: `${(s:,:)csv}` in zsh, not
  `IFS=, read`.
- **Over ssh, when the remote login shell is zsh.** `ssh host '…'` hands the
  command string to the remote user's login shell, so a bash-tested
  `C="apptainer exec … colmap"; $C image_undistorter …` exits **127** there: the
  whole string is looked up as one command name. Observed 2026-10-23 driving a
  GPU box whose login shell was zsh — the same script body ran fine once fed to
  bash. Run multi-line remote work as `ssh host bash -s <<'EOF' … EOF` (or
  `ssh host bash script.sh`), and hold a command in a shell **function**
  (`colmap() { apptainer exec … colmap "$@"; }`), never a string.

### The failure looks like a clean result, not an error

Both halves of that session's evidence were silent. The `gh` loop printed usage
text, and a malformed taskwarrior query minutes later (`task export
status:pending` — taskwarrior wants the filter **before** the command) returned
three empty lists that read exactly like an empty queue. A control re-run with
the correct order returned 457 tasks. Control-test any negative that gates an
action.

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

Observed 2026-09-02 (silverbucket-helper, filing eight issues): every iteration
printed `command not found: tail`, and **nothing was created** — `gh` was already
unreachable by the time the body ran.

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

The failure is loud but **misattributed**: zsh reports the missing command, not
the cause, so the obvious next move is to fix the "missing" tool. Before retrying
a loop that had side effects, establish whether the side effects happened — a
partially-completed run retried from the top creates duplicates.

```zsh
gh issue list --state open --limit 30 --json number,createdAt
```

In the case above the answer was none, because `PATH` died on iteration one
before `gh` was reached. Had it died later, some issues would exist and a blind
retry would have double-filed them.

## 5. A Declaration With Only Expansions Lists Every Parameter

`local`, `typeset`, `declare` and `export` print parameters when they run with
no arguments. An unquoted expansion that is empty contributes no word, so a
declaration whose arguments are all expansions turns into the bare builtin:

```zsh
# Wrong — with `names` unset this is a bare `local`
status_line() { local $names; set_colours; print "${green}ok${rst}"; }
```

Observed 2026-11-12 (dotfiles, a `gh` merge wrapper run through Claude Code's
`!` prefix): that shell had the wrapper functions but not the global array they
took their colour names from. One function printed about 92 KB of parameters,
beginning `0=<function name>`, into the session transcript, and that included
every exported API token. The merge then succeeded, so nothing pointed at the
declaration.

Bash's bare `local` prints nothing, so a function tested under bash shows no
symptom; that part is zsh's own. `typeset`, `declare` and `export` list in both
shells (measured in bash 5.2 and zsh 5.9 with an exported canary variable).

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

Observed 2026-11-26 (a command handed to the user under `!`): `^API_KEY=` expanded
to the ten entries in the local cwd (reproduced with
`zsh -o extendedglob -c 'print -l ^API_KEY='`). The remote `grep` took
`CLAUDE.md` as its pattern and searched files that do not exist on the remote
host. Its `No such file or directory` errors went to stderr and the pipeline's
exit status came from `sed`, so the `&& …` after it still ran and the secret
line was silently missing. The quoted `sed` expression in the same command was
unaffected.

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
- In a directory where nothing matches, `NOMATCH` skips that command with
  `no matches found: ^…` instead, so the symptom depends on the cwd.

## Verifying a Suspected Hit

The first four are testable in one line against a pristine shell (`zsh -f` skips
rc files, so the result is the language's behaviour and not this machine's):

```zsh
zsh -fc 'M=models/x; echo "$M:generateContent"; echo "${M}:generateContent"'
```

```zsh
zsh -fc 'v="a b"; set -- $v; echo "bare: 1=[$1] 2=[$2]"; set -- ${=v}; echo "split: 1=[$1] 2=[$2]"'
```

If the braced or `${=…}` form differs from the bare one, the expansion is the
bug — not the tool you were calling.

For the sixth, compare the word with and without the option; a file listing
means the pattern never reached the command:

```zsh
zsh -o extendedglob -fc 'print -l ^API_KEY='; zsh -fc 'print -l ^API_KEY='
```

For the fifth, count the lines a bare declaration prints. Zsh prints a few
hundred, bash prints `0`:

```zsh
zsh -fc 'f() { local $nothing; }; f | wc -l'; bash -c 'f() { local $nothing; }; f | wc -l'
```
