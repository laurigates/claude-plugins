# Zsh Gotchas: Observed Incidents

One incident per section of [SKILL.md](SKILL.md): how it looked, and what was
concluded first. The [one-line tests](#one-line-tests) confirm a suspected hit.

## 1. `$VAR:word` is a modifier

Observed 2026-09-05 (robocar-unified, probing a replacement Gemini model): three
requests came back `HTTP 404` in **60 ms with an empty body**, and were nearly
reported as "the new model does not support generateContent". The empty body and
the sub-100 ms turnaround were the tell — a real API 404 carries a JSON error and
takes a round trip. The same request with braces returned 200.

- The letters that act on a parameter are `h`, `t`, `r`, `e`, `s`, `a`, `A`,
  `l`, `u`, `q`, `Q`, `c`, `P`, and `g`, `w` or `f` when one of these follows it
  (`:generate` is `:g` + `:e`, `:west` is `:w` + `:e`). They rewrite the string
  without a message. `:s…` often fails with `bad substitution` (`:sort`), but can
  also rewrite silently: with `v=abc`, `$v:status` is `usbc`.
- Other words, and digits, are left alone: `$v:foo`, `$v:path` and `$host:8080`
  come out as typed (zsh 5.9). So the same template works for some words and
  breaks for others; brace it always.

## 2. A word starting with `=` is a command lookup

Observed 2026-09-15 (claude-plugins, session-end): `survey.sh …; echo ======;
distill-survey.sh …` printed the survey, then `(eval):1: ===== not found`, and
the second collector silently never ran. The error names the word minus its
leading `=`, which reads like a missing command rather than a separator.

## 3. No word splitting

Observed 2026-09-16 (verifying three PRs after a merge): the loop printed gh's
usage text three times — *"argument required when using the --repo flag"* — and
verified nothing. The message names a **flag**, so it reads as a wrong invocation
rather than an empty variable, and the obvious next move is to rewrite the `gh`
call that was already correct.

### Over ssh

Observed 2026-10-23 on a GPU box whose login shell was zsh:
`C="apptainer exec … colmap"; $C image_undistorter …` exited 127 there, and the
same script body ran fine once fed to bash.

### The failure looks like a clean result, not an error

The `gh` loop printed usage text, and in the same session a malformed
taskwarrior query (`task export status:pending`: taskwarrior wants the filter
**before** the command) returned three empty lists that read exactly like an
empty queue. A control re-run with
the correct order returned 457 tasks. Control-test any negative that gates an
action.

## 4. `path` is tied to `PATH`

Observed 2026-09-02 (silverbucket-helper, filing eight issues): every iteration
printed `command not found: tail`, and **nothing was created** — `gh` was already
unreachable by the time the body ran.

None of the eight issues existed, because `PATH` died on iteration one. Had it
died later, some would have existed and a blind retry would have filed them
twice.

## 5. A bare declaration lists every parameter

Observed 2026-11-12 (dotfiles, a `gh` merge wrapper run through Claude Code's
`!` prefix): that shell had the wrapper functions but not the global array they
took their colour names from. One function printed about 92 KB of parameters,
beginning `0=<function name>`, into the session transcript, and that included
every exported API token. The merge then succeeded, so nothing pointed at the
declaration.

In bash, `typeset`, `declare` and `export` list parameters too; only the bare
`local` is zsh's own (measured in bash 5.2 and zsh 5.9 with an exported canary
variable).

## 6. Unquoted `^` under `extendedglob`

Observed 2026-11-26 (a command handed to the user under `!`): `^API_KEY=` expanded
to the ten entries in the local cwd (reproduced with
`zsh -o extendedglob -c 'print -l ^API_KEY='`). The remote `grep` took
`CLAUDE.md` as its pattern and searched files that do not exist on the remote
host. Its `No such file or directory` errors went to stderr and the pipeline's
exit status came from `sed`, so the `&& …` after it still ran and the secret
line was silently missing. The quoted `sed` expression in the same command was
unaffected.

In a directory where nothing matches the glob, `NOMATCH` skips the command with
`no matches found: ^…` instead, so the symptom depends on the cwd.

## One-line tests

Word splitting (section 3):

```zsh
zsh -fc 'v="a b"; set -- $v; echo "bare: 1=[$1] 2=[$2]"; set -- ${=v}; echo "split: 1=[$1] 2=[$2]"'
```

If the two lines differ, the missing split is the bug, not the tool.

Unquoted `^` (section 6): compare the word with and without the option; a file listing
means the pattern never reached the command:

```zsh
zsh -o extendedglob -fc 'print -l ^API_KEY='; zsh -fc 'print -l ^API_KEY='
```

Bare declaration (section 5): count the lines a bare declaration prints. Zsh prints a few
hundred, bash prints `0`:

```zsh
zsh -fc 'f() { local $nothing; }; f | wc -l'; bash -c 'f() { local $nothing; }; f | wc -l'
```
