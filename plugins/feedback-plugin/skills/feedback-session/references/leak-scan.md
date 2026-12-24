# feedback-session: leak scan before filing

An issue in a public repository is copied to subscribers and mirrors the moment
it is filed, so private detail has to be found in the draft. The `## Evidence`
section quotes the session and is where most of it sits: home paths, session
ids, hosts, and the name of the repository the session ran in.

`check-issue-draft.sh` reports rows such as
`SEVERITY=ERROR TYPE=home_path LINE=16 MSG=…`. Its header lists every type.
`--project-dir` defaults to the current directory: pass it when the session ran
elsewhere, because the calling repository's name is read from there.

## What the scan does not know

It has no rule for people, codenames or the names of other private
repositories. List the ones the session mentioned, one per line, in a file and
pass it with `--deny-file`. Terms that always apply go under `private_terms:` in
the frontmatter of `~/.claude/session-plugin.local.md`, which this copy of the
script reads too.

## Outcomes

| Result | With `--confirmed` | Without it |
|---|---|---|
| `STATUS=OK` | File | File |
| Only `TYPE=calling_repo_unknown` | File: the directory has no git remote, so there is no repository name to leak | File |
| `STATUS=WARN`, audience `project` | File, and name the rows in the Step 6 summary | The same |
| Any other row | Hold | Ask |
| Scan missing, or exit code 2 | Hold | Ask |

**Hold**: do not file and do not rewrite. Nobody would review the changed text.
Leave the files in `$BODY_DIR` and print one line per draft, which
`session-plugin:session-end` shows in its question:

```
DEFERRED: feedback(<plugin>): <desc> -> <owner/repo>, draft <path>, scan: <REASON value>
```

If the title was flagged, print `<title withheld>` in its place.

**Ask**: rewrite the flagged lines, scan again, then show the user the rows and
the new text with AskUserQuestion: file the rewritten draft, file it as first
written, or skip it. Do not offer the first version when a row is
`TYPE=secret`; tell the user which credential to rotate instead.

A held draft that the user later approves goes through the same **Ask** steps
before it is filed.
