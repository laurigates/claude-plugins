# feedback-session: leak scan before filing

An issue in a public repository is copied to subscribers and mirrors the moment
it is filed, so private detail has to be found in the draft. The `## Evidence`
section quotes the session and is where most of it sits: home paths, session
ids, hosts, and the name of the repository the session ran in.

`check-issue-draft.sh` reports rows such as
`SEVERITY=ERROR TYPE=home_path LINE=16 MSG=…`. Its header lists every type.
The calling repository's name is read from the git remote of `--project-dir`,
one repository per scan. That is why a session that worked in several scans once
for each.

List a private repository in the terms file as `owner/name`. Its bare name is
often an ordinary word (`research`), so add that only when the session mentioned
the repository. Terms that always apply go under `private_terms:` in the
frontmatter of `~/.claude/session-plugin.local.md`, which this copy of the script
reads too.

## Before the first scan

- Audience: `project` only when `gh repo view <owner/repo> --json visibility` says `PRIVATE` or `INTERNAL`; otherwise, also when it cannot be read, `public`. `<owner/repo>` is `$TARGET_REPO`, or `$CWD_REPO` when that is unset.
- Once per run, write `$BODY_DIR/terms`, one per line: every private repository `gh repo list <calling owner> --visibility private --json nameWithOwner --jq '.[].nameWithOwner' --limit 1000` prints, plus the people, codenames, hosts and private repository names this session mentioned.

## Outcomes

| Result | With `--confirmed` | Without it |
|---|---|---|
| `STATUS=OK` | File | File |
| Only `TYPE=calling_repo_unknown`, and the session worked in no repository | File | File |
| Only `TYPE=calling_repo_unknown`, and it did | Scan again with `--project-dir` set to each one | The same |
| `STATUS=WARN`, audience `project` | File, and name the rows in the Step 6 summary | The same |
| Any other row | Hold | Ask |
| Scan missing, or exit code 2 | Hold | Ask |

**Hold**: do not file and do not rewrite. Nobody would review the changed text.
Leave the files in `$BODY_DIR` and print one line per draft, which
`session-plugin:session-end` shows in its question:

```
DEFERRED: feedback(<plugin>): <desc> -> <owner/repo>, labels <labels>, draft <path>, scan: <TYPE> line <N>, <TYPE> line <N>
```

Print row types and line numbers only: `MSG` and `REASON` quote the matched
text. If the title was flagged, print `<title withheld>` in its place.

**Ask**: rewrite the flagged lines, scan again, then show the user the rows and
the new text with AskUserQuestion: file the rewritten draft, file it as first
written, or skip it. Do not offer the first version when a row is
`TYPE=secret`; tell the user which credential to rotate instead.

For a held draft, `session-plugin:session-end` does the rewrite and the new scan
before its one question, so the user approves the text that is filed.
