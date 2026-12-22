# Tool Result Traps — A Rejected Flag Looks Like "No Results"

Moved verbatim from [SKILL.md](../SKILL.md), plus the abbreviated-SHA case.
Open when a `cmd … | jq/grep` pipeline returned nothing, a mutating `gh`/`git`
call printed nothing, or a filter given a short SHA matched nothing, and that is
about to be reported as a result or as done.

## A rejected flag looks exactly like "no results"

Any `cmd … | jq/grep` whose **non-zero exit** yields empty stdout masquerades as
a legitimate empty result. Worst case is a **dedup step**: you conclude nobody
reported the bug and file a duplicate.

Live instance: `gh search issues --state all` is invalid (that flag takes only
`{open|closed}`; `all` belongs to `gh issue list`). It prints usage to stderr,
so a `--jq` pipeline emits nothing — six consecutive false "no duplicate"
verdicts. Use `gh api --paginate "repos/O/R/issues?state=all"` + `grep` instead
(it returns PRs too; discriminate on `.pull_request`).

**The same trap on a *write*, which is worse.** A rejected flag on a command
meant to *change* something reports nothing and changes nothing, so "no output"
reads as success. Observed 2026-08: `gh issue comment <n> --body … --jq
.html_url` — `gh issue comment` has no `--jq` (it prints a URL, not JSON). The
call emitted nothing and posted no comment, so the cross-link between two
freshly-filed issues simply did not exist. Caught only by reading the issue back
afterwards. On a read you get a wrong answer; on a write you get a **silently
skipped action you will later report as done**.

**Worse still: an *accepted* flag that takes your stdin marker literally.** The
two cases in this section at least do nothing. A flag that is valid but means something
other than what you assumed writes **wrong content, successfully** — exit 0, a
URL printed, nothing to notice. Observed 2026-08:

```
# Wrong — --body takes a literal string, so the body becomes "-"
gh pr create --title "…" --body - <<'EOF'
## What
…
EOF
```

`gh`'s `--body` is a plain `string`; only `--body-file` documents `"-"` as
stdin (same split on `gh pr create`, `gh issue create`, `gh pr comment` — check
with `gh <cmd> --help | grep -- --body`). The heredoc was piped to a stdin
nobody read, `-` became the entire PR description, and the PR rendered as one
empty bullet. Caught only when a human said the description looked wrong.

- **Write the body to a file and pass `--body-file <path>`** (or `--body-file -`
  if you really want stdin). This also dodges the multi-line quoting mess —
  same instinct as `copy-paste-commands.md`.
- Append `; echo "EXIT=$?"` to any one-shot mutating `gh`/`git` call whose
  output you are not otherwise reading.
- **Verify the side effect, not the exit code**, for anything you will tell the
  user is complete — re-read the comment, the label, the pushed ref. For a body
  you authored, read it *back*: `gh pr view <n> --json body --jq '.body | length'`
  against a length you expect. A 1-char body is the tell.

**An accepted flag with an abbreviated value: a short SHA matches nothing.**
`gh run list --commit <sha>` passes the value to the Actions API's `head_sha`
filter, which compares the full 40-character SHA exactly. A 7-character short
SHA is accepted, matches no run, and exits 0 with an empty list. `gh run list
--help` says only "Filter runs by the SHA of the commit". Observed 2026-11: a
release-workflow poll on a short SHA came back empty 30 times while the run for
that commit had already completed, and the empty list read as "the push
triggered no workflow". Reproduced on gh 2.89.0 against one commit:

```
gh run list -R <owner>/<repo> --commit <40-char-sha> -L 100 --json databaseId --jq length   # 15
gh run list -R <owner>/<repo> --commit <7-char-prefix> -L 100 --json databaseId --jq length # 0, exit 0
```

- **Resolve the full SHA first**: `sha=$(git rev-parse <ref>)`, then pass
  `--commit "$sha"`. `git rev-parse HEAD` gives the full form, and so does
  `gh pr view <n> --json headRefOid`.
- The same holds for any API filter keyed on a SHA (`head_sha` on
  `repos/{o}/{r}/actions/runs`). Git expands an abbreviated SHA; GitHub's
  filter parameters compare the whole string.

**Control-test every negative that gates an action.** Re-run the same command
shape against a term you know is present; if the control also returns nothing,
the tool is broken, not the result empty. One control run caught all six in this section.
This is `never-fabricate-test-identifiers.md`'s known-good control, applied to
search.

## An ignored filter looks exactly like a filtered result

The mirror of [§ A rejected flag looks exactly like "no results"](#a-rejected-flag-looks-exactly-like-no-results):
the call exits 0 and returns a plausible, non-empty list, but the server
dropped part of the request — a misspelled search qualifier, a parameter the
endpoint does not take, a filter value it does not recognise. The rows are real;
they are not the rows you asked for. A model reading such output often notices
the mismatch and reports the result anyway (arXiv 2611.20595). That paper moves
the check into the harness, testing each result against invariants any correct
response satisfies, so write the check as a `jq -e` assertion rather than
judging the output by reading it. `jq -e` exits 1 when the last value is
`false` or `null`.

Two invariants hold for any filter:

- **Every returned item satisfies the filter you sent.** Request the filtered
  field in `--json` and assert it on every row:

  ```
  gh pr list --search "head:feat/x" --state all --limit 200 --json number,headRefName | jq -e --arg b feat/x 'all(.[]; .headRefName == $b)'
  ```

- **A filtered count is no larger than the unfiltered count.** Both calls need
  a `--limit` above the expected count: `gh pr list` returns 30 items by
  default, and two capped lists compare equal whether the filter applied or not.

  ```
  total=$(gh pr list --state all --limit 1000 --json number --jq length)
  gh pr list --state all --limit 1000 --search "head:feat/x" --json number | jq -e --argjson total "$total" 'length <= $total'
  ```

Notes on the assertion:

- `all(.[]; …)` on an empty array is `true`, so it says nothing about an empty
  result; that case is [§ A rejected flag looks exactly like "no results"](#a-rejected-flag-looks-exactly-like-no-results)
  and its control.
- Exit 4 means `jq` got no input: the `gh` call failed, not the invariant.
- Pass the expected value with `--arg`, not by splicing it into the filter
  string, so a quote in a branch name cannot change the expression.
- Chain the next step on the exit code (`… | jq -e '…' && next-step`) so a
  violating result never reaches it.
- `head:` is an exact branch-name match, not a prefix; `gh-json-fields.md`
  § Search qualifiers covers that case. The `all(.[]; …)` assertion checks
  that the match held.
