# Routine prompts

Scheduled Routines that operate on this repository, checked in so their prompts
are reviewable and diffable.

| File | Routine | Schedule |
|------|---------|----------|
| [`resolve-claude-plugins-issues.md`](resolve-claude-plugins-issues.md) | `trig_01Q4ScmAWZfGkCaTd43eLwg3` — "Resolve claude-plugins repo issues" | daily `CRON_TZ=Europe/Helsinki 0 9 * * *` (07:00 UTC in winter, 06:00 UTC in summer) |

## Why these live in the repo

A Routine's prompt is stored server-side. It has no version history, no diff, no
review, and no CI. Between 2026-08-11 and 2026-09-03 the issue-resolving Routine
stopped emitting the `<!-- routine:needs-decision v1 -->` marker its own prompt
declares mandatory, and nothing surfaced it — because the failure mode is
*silence* (see below). Checking the prompt in gives the guard a place to stand:
`scripts/check-routine-prompt.sh` asserts the invariants that broke.

These files are the prompts the Routines **execute**. Each Routine's stored
prompt is a fixed pointer (below) that reads the file from `origin/main` of its
own checkout at the start of every run, so a merged change takes effect at the
next run with no paste. The Routines were created through the HTTP API, so
agents cannot update the stored pointer (`update_trigger` returns *"Agents can
only update routines they created"*); it changes only if the pointer itself has
to.

### The stored pointer

Lauri chose on 2026-11-30 to paste this once into Routine
`trig_01Q4ScmAWZfGkCaTd43eLwg3` in place of the full prompt. Until it is pasted,
the Routine still runs the last full copy pasted into it.

```
You are the scheduled issue-resolving Routine for this repository. Your
instructions live in the repository so that every change to them is reviewed.

1. Run `git fetch origin main`.
2. Print them with:
   git show origin/main:docs/routines/resolve-claude-plugins-issues.md | sed -n '/^<!-- BEGIN ROUTINE PROMPT -->$/,/^<!-- END ROUTINE PROMPT -->$/p'
3. Follow the printed instructions exactly; they are your whole task.

If the fetch fails, or the output is empty or lacks either marker line, do
nothing else and make that failure your final message.
```

`scripts/check-routine-prompt.sh` asserts both marker lines, because the
pointer's extraction depends on them.

## The failure this documents

The Routine posts as the repo owner, so every comment in an issue thread — its
own questions and the owner's replies — carries the same `user.login` and
`author_association: OWNER`. Authorship cannot distinguish them. Three
consequences, all observed:

1. **The marker is the only anchor, and it does not survive the trip.** Step 3
   branches on *"has the owner commented after your marker comment"*. Without the
   marker there is no anchor, so the branch is undecidable — and the marker is
   an HTML comment, which has been observed reaching GitHub three different ways
   depending on the posting path: preserved (#2119, 2026-08-14), entity-escaped
   so it renders as visible text and fails a literal match, and **silently
   stripped**, leaving an orphan blank first line (#2141 2026-08-11, #2569
   2026-09-03, and a comment posted from this session with a marker that was
   verifiably sent). No error is raised on any of these paths. A signal that
   survives only some of the paths that post it cannot anchor a state machine,
   so v2 makes the marker visible markdown and the footer authoritative.
2. **The undecidable case defaults to silence.** The fall-through branch is
   *"do nothing at all. Silence here is the feature."* A dropped reply is
   therefore indistinguishable from correct operation. #2141 sat answered and
   unread for a month on exactly this path.
3. **A false state record compounds it.** The phrase `Proceeding on:` marks a
   reply as consumed. #2119 carries a `Proceeding on:` comment that explicitly
   did *not* proceed and did *not* clear the label, so a later run re-deriving
   state from the thread reads an unconsumed reply as handled.

The corrected prompt adds an author-independent identity signal (a footer on
every comment, not just questions), verifies both signals after posting rather
than checking comment length, adds an explicit no-anchor recovery branch instead
of falling through to silence, requires the run summary to account for every
labelled issue, and reserves `Proceeding on:` for actual unblocking.

## Group-level work (2026-11)

On 2026-11-01 backlog triage grouped related issues under `epic` tracking
issues (as native sub-issues). The prompt originally dispatched one subagent and
one PR per issue, so siblings whose implementations interact were built
independently and reconciled afterwards. The prompt now treats an epic's (or
milestone's) group as the unit of work, per `.claude/rules/issue-grouping.md`:

| Rule | Prompt step |
|------|-------------|
| A group's actionable members go to one subagent and land as one PR, one commit per issue | 4, 5, 6 |
| Blocked siblings (decision label, `blocked`, another `needs:*` label, open `blocked_by`) stay out and are named; the whole group is deferred when the actionable half would be redone after the decision | 4.1 |
| Cap: 3 work units and 6 issues per run; a group counts as one unit, each member toward the 6 | 4 |
| Ungrouped issues (no epic, no milestone, not exempt) come from `scripts/check-issue-grouping.sh` and are reported under `UNGROUPED`, not worked, unless the fix touches a single file | 1.5, 4.2, 7 |
| The exempt list (recurring machine-filed and feedback issues) lives only in `scripts/issue-grouping-exempt.txt` | 1.5 |

Once the pointer is pasted, these steps take effect at the Routine's next run
after they merge.

## Labels the Routine reads (2026-11)

The prompt names every label it acts on. `scripts/check-routine-prompt.sh`
(invariant 8) fails if the decision label goes back to being chosen from a list.

| Label | What the Routine does with it | Prompt step |
|-------|-------------------------------|-------------|
| `needs:decision` | The decision queue. It is the only label the Routine adds or removes, and an issue carrying it is not worked | 3, 4 |
| `blocked`, and every other `needs:*` label (`needs:human`, `needs:hardware`) | Excluded from the work. The Routine neither sets nor clears them | 1.3, 4.1 |
| `wontfix`, `duplicate`, `on-hold`, `epic` | Excluded from the work | 1.3 |
| `question` | Not read. It keeps GitHub's meaning, "further information is requested" | none |

`needs:decision` stays in the Step 1 inventory although it is a `needs:*`
label, because Step 3 has to read those threads for a reply.

`needs:*` and `blocked` are the label names shared across the laurigates
repositories; `laurigates/mcu-tinkering-lab` already uses them. Before this
change the prompt used this repo's own names: `needs-human` for work that needs
Lauri, and for decisions "the closest existing" label from `needs-decision`,
`needs-input`, `question`, `blocked`, which in this repo was `question`. Three
things moved:

- `needs-human` is `needs:human`.
- The decision label is `needs:decision`, by name.
- `blocked` and the other `needs:*` labels keep an issue out of the work.

The lookup was removed because it made every label in its list part of the
Routine's state. Adding one of those labels to the repo for another purpose
could move the Routine onto a label that no open thread carries. Provisioning
the shared set here adds `blocked`, which was in the list.

The prompt half follows from a merge once the pointer is pasted. The
`needs-human` label and the open decision threads on `question` are changed by
hand, in the order #3563 gives. Until that issue is closed, this page and the
repository's labels disagree.

## Working alongside the Routine

Two constraints for any session that touches issues the Routine tracks
(observed in the 2026-11-01 triage):

- **A decision thread is in the queue only while it carries `needs:decision`.**
  Step 3 finds its open questions by that label and nothing else. Moving a
  thread to `question`, `blocked` or another `needs:*` label, or renaming
  `needs:decision`, orphans it: the Routine stops reading it for a reply and
  may ask again under the label it does read. Change the label name only
  together with the prompt and every open thread, in one pass.
- **Record a relayed answer as a decision, and release the label yourself.** An
  answer Lauri gives in another session and an agent posts carries the
  `_Generated by [Claude Code]…_` footer. Start the comment's first line with
  `Decision (Lauri, <date>):`. When nothing else blocks the work, remove
  `needs:decision` (and add `agent-ready`) in the same pass, so the issue leaves
  the needs-decision state machine and Step 2 classifies it from the record.
  When the decision is conditional, keep the label and name the pending item in
  the comment. Step 3.1 also reads such a record as the owner's reply rather
  than its own anchor, as a fallback for records posted without releasing the
  label (#3787, Lauri's decision 2026-11-27: both).

## Related

- [`docs/issue-lifecycle.md`](../issue-lifecycle.md) — who processes each
  machine-filed and feedback issue type, what completed means, and when it
  closes. Every such issue repeats this under `## Processing`, so a run can
  tell a report it should work from one it should leave alone.
- `.claude/rules/issue-grouping.md` — why related issues are grouped, and how
  new issues join a group.

- `.claude/rules/loop-integrity.md` — the sibling failure class: a self-continuing
  loop that leaves no resumable state behind. An async decision queue is the same
  shape, with the issue thread as the state packet.
- `.claude/rules/offload-to-deterministic-substrate.md` — why the marker check is
  a script assertion rather than an instruction the run is asked to remember.
- `.claude/rules/regression-testing.md` — `scripts/check-routine-prompt.sh` is
  this document's guard.
