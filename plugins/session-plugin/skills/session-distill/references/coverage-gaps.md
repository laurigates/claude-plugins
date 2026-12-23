# session-distill — Coverage gaps ([GAP])

A `[GAP]` records an operation the session did by hand that no skill covers. It
is one comment on a single standing issue, the register, so a second session
that meets the same gap can see the first. Two distinct runs make it ready for
a `[PROMOTE]` proposal.

## What qualifies

All three hold. One sighting is enough, and no plugin or skill has to be named.

1. The session or a subagent did a multi-step operation by hand. One operation
   is one result someone would ask for, with the scripts and waits that served it.
2. No skill, recipe or rule covers it, or the nearest one stopped short of the
   step done by hand. Read that skill and its references first; a description
   does not settle a close match.
3. Another repository could need it.

| Instead | Goes to |
|---|---|
| Specific to this repo, or this repo's own skill or recipe stopped short | the `[NEW]` / `[UPDATE]` rows in [routing.md](routing.md) |
| A loaded skill gave wrong guidance | `feedback-plugin:feedback-session` |
| A skill covered it but was not loaded | session-end's `covered but not loaded` report line; not recorded |

## The record

Write one file per gap into a directory from `mktemp -d`. The register is
public: rewrite in generic terms, with no repo, host, person, path or name of
the user's own product. Name a public tool when the operation makes no sense
without it, and describe a project's own skill instead of naming it.

```text
gap: <slug: 3 to 60 of a-z, 0-9 and ->

Operation: <what was done, in one line>
Steps done by hand: <the steps, in order>
Nearest coverage: <plugin:skill and what it lacks, or none>
Possible home: <a plugin, a new skill, or unknown>
Existing issue: <#N, or none>
```

At most three records per session: keep the ones most likely to recur in
another repository, and report the others as dropped (over the cap).

## Recording it

1. List the register and reuse a slug that names the same operation. Skip a gap
   whose slug is `resolved`. On `REASON=register_missing` or
   `register_ambiguous` nothing can be recorded: stop here and report each gap
   as waiting, with that reason. It is not a `DEFERRED:` line, because approving
   it could not post it.

   ```sh
   bash "${CLAUDE_SKILL_DIR}/../../scripts/coverage-gap-register.sh" --list
   ```

2. Search the `REGISTER_REPO` it prints for an open issue that already asks for
   the capability (`gh issue list -R <repo> --state open --search "<words>" --json number,title`),
   and name it under `Existing issue`.
3. Write the deny file and cold-read the records as
   [session-workflow-capture Step 5](../../session-workflow-capture/SKILL.md#step-5-gate-every-draft)
   describes for a `public` draft, with two differences: the deny file lists the
   private repositories of every owner the session touched
   (`gh repo list <owner> --visibility private --json name --jq '.[].name' --limit 1000`), and one
   `agent-patterns-plugin:cold-read-gate` pass covers all the records together.
   Tell the reader they are notes that ask for no action, so a missing ask is
   not a defect. When a `gh repo list` call fails, return the records as
   `DEFERRED:` lines. The script refuses a deny file without a term: when there
   is truly none, list the calling repository's name. A record whose cold read fails twice, or cannot run, is not passed to the
   script: return it as a `DEFERRED:` line.
4. Record each one. The script runs the privacy scan itself.

   ```sh
   bash "${CLAUDE_SKILL_DIR}/../../scripts/coverage-gap-register.sh" --record <file> --session-id "${CLAUDE_SESSION_ID}" --deny-file <terms-file>
   ```

| `OUTCOME=` | Do |
|---|---|
| `RECORDED`, `DUPLICATE_RUN` | Report it with its `COMMENT_URL`, or as already recorded by this run. With `PROMOTE_READY=true`, and no open PR naming the slug, also propose `[PROMOTE] <slug> — seen in <SIGHTINGS> runs` |
| `RESOLVED` | Report the `RESOLUTION`; propose nothing |
| `DEFERRED` | A scan warning can be reworded and tried once more. Otherwise return `DEFERRED: [GAP] <slug> — <REASON> — <record path> — <deny file path>`. When `--list` already shows a run for the slug, approving this record makes it the second: also return `DEFERRED: [PROMOTE] <slug> — ready once its record is posted`, so one question covers both |
| `BLOCKED` | Rewrite the flagged lines and run it once more. Blocked again: report it as dropped, never deferred |
| `FAILED` | Return the same `DEFERRED:` lines; for a missing or ambiguous register, do as in step 1 |

The script posts without a question only when every remote of the calling
repository belongs to the register's owner. For an employer's, a client's or
another third party's repository, or when no owner can be read, the record
waits for the user. A session that also worked in such a repository passes
`--project-dir <that checkout>`.

Add `--approved` only for a record the user selected in session-end's question,
or, when this skill runs on its own, in an `AskUserQuestion` that shows the
record's text. If a permission check denies the post, return the `DEFERRED:`
line; do not post by another route.

## Register body

The maintainer opens the register once, titled
`Coverage gaps: operations no skill covers` and labelled `epic`. The script
finds it by that label and title prefix and never creates it.

```markdown
Operations that sessions did by hand because no skill covers them. One comment
per run; the same `gap:` slug from two runs makes it a candidate for a skill.

## Processing

- **Processed by:** `session-plugin:session-distill`, which proposes a `[PROMOTE]` PR once a gap has two runs, and the maintainer, who approves or declines it.
- **Completed means:** each gap has a comment whose first two lines are `gap: <slug>` and `resolved: <merged PR, or declined and why>`.
- **Closes:** never. It is a rolling issue.
```
