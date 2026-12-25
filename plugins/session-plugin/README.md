# Session Plugin

Session bookends for Claude Code: a read-only **spinup** briefing at
session start, a **wrap** capture pass at session end, a **distill** pass
for durable learnings, a **workflow capture** pass that turns this session's
Workflow-tool scripts and workflow friction into issues, and a
**session-end orchestrator** that runs the reversible passes at once and asks
once for anything outward-facing.

Design background: [`docs/archive/session-plugin-workflow.md`](../../docs/archive/session-plugin-workflow.md)
(two-speed feedback architecture, decisions D1–D5) and the flow diagram
[`docs/diagrams/two-speed-feedback.d2`](../../docs/diagrams/two-speed-feedback.d2).

## Skills

| Skill | Purpose |
|---|---|
| `session-spinup` | Read-only session-start briefing: open taskwarrior tasks, git state (uncommitted / unpushed / open PRs), optional journal todos |
| `session-wrap` | End-of-session capture of loose threads to taskwarrior, an optional journal, GitHub follow-up issues, and upstream issue/PR candidates (track-for-later or verify-then-file, never blind). Skips anything an open PR/issue already tracks — those resurface via `session-spinup` |
| `session-end` | Orchestrator: one survey; runs the reversible part of wrap / distill / taskwarrior-sync / blueprint tracker-sync at once, files gated workflow-capture issues and feedback issues, then asks **one** question for the rest of the outward-facing items (journal, GitHub filings, `[PROMOTE]` PRs). Never walks the untouched taskwarrior backlog. Every run checks for operations done by hand that no skill covers and prints the result. Ends every run with a copyable handoff prompt for continuing in a new session |
| `session-workflow-capture` | Turns the Workflow-tool scripts this session ran into issues: a reusable pattern becomes a proposal to save or template it (calling repo when repo-specific, the plugins repo when generic), and friction in a workflow becomes a fix request. Generic drafts pass the `check-issue-draft.sh` leak scan and `agent-patterns-plugin:cold-read-gate` before filing; friction in plugin-shipped workflows is filed in `feedback-plugin:feedback-session`'s `session-feedback` shape so its weekly friction review reads it. `--usage` reports how often saved workflows actually run, from the read-only `workflow-capture-survey.sh` collector |
| `session-distill` | Routes each durable learning from this session to one home — a `.claude/rules/` entry, a justfile recipe, a process capture (project-local `.claude/skills/` or `scripts/`+recipe), a marketplace plugin PR, or a comment on the [coverage-gap register](#coverage-gap-register-scriptscoverage-gap-registersh); driven by the read-only `distill-survey.sh` collector |

`session-end` also references `feedback-plugin:feedback-session` (the
plugin-feedback pass) and `blueprint-plugin:blueprint-feature-tracker-sync`
(the blueprint tracker-sync pass, offered when the session left closed
WO-linked tasks undrained from the feature tracker) by name only; if the
referenced plugin isn't installed the pass is skipped.

## Harness compatibility

The five skills carry no `compatibility: claude-code` marker, so harness
adapters that honour that marker list them.

| Harness | Status |
|---|---|
| Claude Code | Full: skills, all three hooks, `${CLAUDE_SKILL_DIR}`, the session transcript |
| pi, with the claude-plugins adapter | Skills work. The adapter resolves `${CLAUDE_SKILL_DIR}` and exports `PI_SESSION_FILE`, which `distill-survey.sh` and `workflow-capture-survey.sh` read as a second transcript format. Where `AskUserQuestion` or the Skill tool is absent, the skills ask in plain text and read sibling `SKILL.md` files directly. The adapter runs both nudges: the spinup hook unchanged on `session_start`, and the end nudge's gates over pi's session on `agent_settled` ([`docs/pi-export.md`](../../docs/pi-export.md#session-nudges)) |
| OpenCode, with the claude-plugins adapter | Skills work as in pi: the adapter resolves `${CLAUDE_SKILL_DIR}` and `${CLAUDE_SESSION_ID}` ([#2662](https://github.com/laurigates/claude-plugins/issues/2662)), and the plain-text fallbacks apply where `AskUserQuestion` or the Skill tool is absent. The adapter sets `OPENCODE_SESSION_ID` on every `bash` call, and `distill-survey.sh` reads the session through `opencode export` as a third transcript format ([#2725](https://github.com/laurigates/claude-plugins/issues/2725)). The adapter runs both nudges: the spinup hook unchanged on `session.created`, and the end nudge's gates over the session's messages on idle ([`docs/opencode-export.md`](../../docs/opencode-export.md#session-nudges), [#2802](https://github.com/laurigates/claude-plugins/issues/2802)) |

## Configuration (`session-plugin.local.md`)

The skills are journal-agnostic by default (taskwarrior + GitHub only).
To add a journal destination/source (e.g. Obsidian daily notes), create:

- `.claude/session-plugin.local.md` in a project (wins), or
- `~/.claude/session-plugin.local.md` user-globally

YAML frontmatter carries the journal settings (`journal`,
`journal_path`, heading targets, `journal_scopes`); the markdown body
carries scope-detection heuristics and your taskwarrior project-naming
map. Full schema and a worked example:
[`skills/session-wrap/REFERENCE.md`](skills/session-wrap/REFERENCE.md).

Add `.claude/*.local.md` to the project's `.gitignore` — the file is
user-local by convention (`agent-patterns-plugin:plugin-settings`).

## Hooks

| Hook | Event | Behavior |
|---|---|---|
| `session-spinup-nudge.sh` | SessionStart (startup/resume) | Injects a one-time context note when open threads exist (dirty tree, unpushed commits, open tasks for the cwd project, assigned GitHub issues). Names the scope the task count actually came from, so a remote-resolved or all-projects-fallback count is not passed off as `project:<basename>`. Informational only — never blocks |
| `session-end-nudge.sh` | Stop | Offers `session-plugin:session-end` at most once per session when the user's own messages carry a wind-down phrase. Collapses the former separate wrap + distill nudges (design D4). Taskwarrior on PATH counts as something to capture into; the hook does not query the task store, and the offer already names updating the tasks the session touched (#2360) |
| `session-ledger.sh` | Stop, SessionEnd | Records each session with 3+ genuine user turns in a ledger until an end-of-session skill appears in its transcript, so closing a session without `session-end` leaves a resumable record. Prints nothing; see [Unfinished-session ledger](#unfinished-session-ledger) |

The Stop nudge is deliberately conservative:

- counts only **genuine** user turns — tool results and slash-command
  expansions are excluded from both the turn floor and the wind-down
  phrase scan (a previous nudge matched a skill's own injected markdown
  and fired mid-skill). Harness-injected user-role lines are excluded
  too: `isMeta` records, any non-human `origin` kind (task notifications,
  scheduled check-ins), and task-notification, system-reminder, webhook
  and PR-activity `<wake>` bodies (#3180)
- scans only the **latest** genuine user message for the wind-down phrase
- stays **silent when the assistant's last message ends with a question
  or proposes a next step** ("Next step", "Want me to", "Should I", …),
  since the session is still mid-flow
- stays **silent when session-wrap / session-end / session-distill /
  session-workflow-capture is already in the transcript** — the skill owns the flow; the hook never
  races a pending confirmation
- requires something to capture into (taskwarrior on PATH, or a
  `.claude/rules/` / justfile surface)

Pre-silence either nudge for a session:

```
touch ~/.cache/claude-session-end-nudge/<session_id>
touch ~/.cache/claude-session-spinup-nudge/<session_id>
```

Regression tests: `hooks/test-session-end-nudge.sh`,
`hooks/test-session-spinup-nudge.sh`, `hooks/test-session-ledger.sh`
(run directly with bash).

### Unfinished-session ledger

No hook can stop a session from closing: SessionEnd is notify-only, and a
closed terminal window or a killed process may fire nothing. The ledger
therefore writes early and clears late:

1. On every Stop, once the session has 3+ genuine user turns
   (`SESSION_LEDGER_MIN_TURNS`), `session-ledger.sh` writes
   `<session_id>.json` (cwd, transcript path, turn count, last user message)
   to `${XDG_STATE_HOME:-~/.local/state}/claude-session-plugin/unfinished/`
   (`SESSION_LEDGER_DIR` overrides).
2. SessionEnd stamps `ended_at` and the reason. An entry without one is a
   session still running, or one that was killed.
3. Once session-wrap, session-end, session-distill or
   session-workflow-capture appears in the transcript, the next Stop or
   SessionEnd deletes the entry. `claude --resume <id>` keeps the session
   id, so resuming and running `/session-plugin:session-end` clears it.
4. At the next startup, `session-spinup-nudge.sh` names the unwrapped
   sessions in the same repo with their resume command and counts the rest.

```
bash plugins/session-plugin/scripts/unfinished-sessions.sh --list            # all, most recent first
bash plugins/session-plugin/scripts/unfinished-sessions.sh --dismiss <id>    # nothing left to capture
bash plugins/session-plugin/scripts/unfinished-sessions.sh --prune           # transcript deleted
```

`CLAUDE_HOOKS_DISABLE_SESSION_LEDGER=1` turns the hook off. The ledger is
local to the machine the session ran on: a cloud session writes it inside
its container, which is discarded, so cloud sessions are not covered.
Regression tests: `hooks/test-session-ledger.sh`,
`scripts/tests/test-unfinished-sessions.sh`.

## Shared collector (`scripts/session-survey.sh`)

The read-only survey that `session-spinup`, `session-wrap`, `session-end`,
and the spinup nudge hook all need — project detection, git state, branch
PRs, taskwarrior tasks (each with its **stable UUID**), GitHub-issue dedup
against taskwarrior, staleness, journal-todo extraction, and recent
commits — lives in one place instead of being re-implemented inline four
times. It emits `structured-script-output.md`-style `=== SECTION ===` /
`KEY=VALUE` blocks so the skills consume a compact digest rather than
re-parsing raw JSON, and every section is exit-0 on empty (parallel-safe).

The script is **read-only by contract**: detection and collection only.
All writes and judgment stay in the invoking skill.

| Flag | Adds |
|---|---|
| (none) | PROJECT, GIT, TASKWARRIOR, STALE_ACTIVE_ELSEWHERE, PRS |
| `--with-dedup` | GITHUB_DRIFT (assigned-open issues minus those tracked in taskwarrior, plus unanswered Discussions) |
| `--with-journal --journal-path <dir>` | JOURNAL (unchecked todos from the most recent dated note) |
| `--with-commits` | COMMITS (recent commit subjects) |
| `--with-blueprint` | BLUEPRINT (manifest/tracker presence, ready/blocked/in-flight feature counts, closed-but-undrained WO-linked tasks). Degrades to `MANIFEST=false` + zeroed counts when the repo isn't blueprint-enabled |
| `--summary` | coarse counts only (used by the nudge hook) |
| `--project <name>` | override the detected project (also makes its zero *confident* — see below) |
| `--recent-days <n>` | recency window for the all-projects task fallback (default 2) |

| Env seam | Purpose |
|---|---|
| `SESSION_SURVEY_GH_TIMEOUT` | per-`gh`-call budget in seconds (default 8) |
| `SESSION_SURVEY_RECENT_DAYS` | default for `--recent-days` |
| `SESSION_SURVEY_TASK_BIN` / `_GIT_BIN` / `_GH_BIN` | binary overrides (tests) |

Both numeric knobs are validated, and their effective values are echoed
into the digest (`RECENT_DAYS=` in `TASKWARRIOR`, `GH_BUDGET=` in
`PRS`). A non-numeric value falls back to the documented default and is
reported (`RECENT_DAYS_INVALID=`, `GH_BUDGET_INVALID=`) rather than
silently degrading — unvalidated, they
produced exactly the silent zeros the rest of this collector exists to
avoid (`RECENT_TASK_COUNT=0` for every task; `GH_READY=false` for every
call, because the watchdog's `sleep` failed instantly and killed them).

### Degrade, don't die

Every no-network section (PROJECT, GIT, TASKWARRIOR, JOURNAL, COMMITS,
BLUEPRINT, STALE_ACTIVE_ELSEWHERE) is emitted **before** the
GitHub-backed ones, and the `gh` calls run **in parallel**, each under its
own watchdog bounded by `SESSION_SURVEY_GH_TIMEOUT`. A hard kill at the
SessionStart hook's timeout therefore truncates the digest rather than
producing nothing at all. `--summary` — the hook's own mode — obeys the
same ordering: its local keys are written before the GitHub wait, so a
kill mid-`gh` truncates that block too. There is deliberately no
`gh auth status` probe — that was a network round-trip spent deciding
whether to make network round-trips. `GH_READY` is derived from whether a
real query returned 0, so an unauthenticated, absent, or timed-out `gh`
still reads as "not queried" (`GH_READY=false`, plus `GH_TIMEOUT=true` as
a diagnostic) and never as a clean zero.

A bare `GH_READY=false` is undiagnosable, though, so it always ships with
`GH_FAIL_REASON=` — `timeout` (raise the budget), `auth` (`gh auth
login`; re-running is futile), `cloud-restricted` (a Claude Code cloud
session's proxy refuses GraphQL; read GitHub state from the MCP tools, and
the open-PR list falls back to REST search, marked `PRS_SOURCE=rest-search`),
`no-cli` (no `gh` on PATH — fall back to
the GitHub MCP tools), `no-remote` (nothing to query), `api-error` (a 5xx
or network failure — re-run), or `unknown`. The last two also carry
`GH_FAIL_DETAIL=`, the first line of `gh`'s stderr, sanitised to one
`KEY=VALUE` row. The budget is 8s rather than 4s because a
`pr list --author @me` resolves the `@me` handle *before* it can run the
query — 4s covered two round-trips only on a fast link, and every overrun
silently disabled the dedup guard. The calls are backgrounded, so the
higher ceiling costs wall-clock time only when something is actually
slow. Each mode makes exactly the
calls whose output it prints: the summary prints `GH_READY` and
`ASSIGNED_ISSUES`, so it issues the assigned-issue query even without
`--with-dedup`.

### Unanswered Discussions

`gh` has no discussion subcommand, so `--with-dedup` makes one GraphQL call
for the first 100 open Discussions and `GITHUB_DRIFT` reports those in an
answerable category that are not yet answered. Answerability is GitHub's own
`category.isAnswerable`, never a category name, so adding or retiring a
category needs no change here. The filter is `isAnswered != true` because
GitHub returns `isAnswered: null` outside answerable categories. `--summary`
never makes the call, even with `--with-dedup`, because the summary never
prints the block.

| Key | Meaning |
|---|---|
| `DISCUSSIONS_QUERY_OK` | `true` when the query answered; always emitted |
| `DISCUSSIONS_UNANSWERED` | count of unanswered threads; emitted **only** when `DISCUSSIONS_QUERY_OK=true` |
| `DISCUSSIONS_ENABLED` | `false` means the repo has Discussions switched off, so the zero is genuine |
| `DISCUSSIONS_TRUNCATED` | `true` when more than one page of open threads exists |
| `DISCUSSION_<n>_NUMBER` / `_CATEGORY` / `_URL` / `_AGE_DAYS` / `_TITLE` | one row set per unanswered thread |
| `DISCUSSIONS_FAIL_REASON` | present when `DISCUSSIONS_QUERY_OK=false`: `GH_FAIL_REASON`'s vocabulary, plus `no-jq` |

The query has its own ok-key rather than riding on `GH_READY`: the list calls
can succeed while GraphQL fails, and a failed query must not print a zero.
`GH_READY`, `GH_FAIL_REASON` and `GH_FAIL_DETAIL` come only from the list calls,
so a Discussions failure never flips or renames them, even when the list calls
also fail. A failed query reports only through `DISCUSSIONS_FAIL_REASON`.

### Git state reports both directions

The `GIT` section carries `IN_GIT`, `BRANCH`, `DIRTY`, `UNPUSHED`, and
`BEHIND` — the last two are the two directions a checkout can diverge:

| Key | Meaning | On no upstream / detached HEAD |
|---|---|---|
| `UNPUSHED` | Commits HEAD holds that upstream does not (`@{u}..HEAD`) | `0` |
| `BEHIND` | Commits upstream holds that HEAD does not (`HEAD..@{upstream}`) | `0` |

`BEHIND` reads `@{upstream}` rather than a hardcoded `origin/main`, so it
resolves per branch and degrades to `0` — silently, exit 0 — wherever there
is no upstream to compare against. That means `BEHIND=0` is *never* evidence
the tree is current, only that nothing said otherwise.

`BEHIND` ≥ 1 is a **caveat, not an error**: `STATUS` stays `OK`, exactly as
it does for `PROJECT_CONFIDENCE=low`. It says everything read from this tree
was read against a stale basis — the failure it exists to prevent is a
confident, specific finding about a bug that was already fixed upstream, with
nothing in the digest hinting the checkout had fallen behind.

#### Which repository do `GIT` and `PRS` describe?

`GIT` and `PRS` normally read the repo at `--project-dir` — `GIT` directly,
`PRS` because every `gh` call is launched with that cwd, so `gh` resolves the
repo from the same checkout's remote. When the cwd lands inside a **nested**
checkout (an untracked upstream fork living inside the workspace repo), both
sections would describe a different repository's branch, dirt and PRs, so the
collector **resolves them from the workspace root instead** and says it has:

| `GIT_SCOPE` | Which repo the rows describe | `GIT_CONFIDENCE` |
|---|---|---|
| `repo` | The checkout at `PROJECT_DIR` | `high` |
| `workspace-root` | An **undeclared outer repo** containing that checkout — `GIT_ROOT=` names it, `GIT_NESTED_REPO=` names the nested checkout stepped out of | `low` |
| `none` | Not in a git repo at all | `low` |

Two containments are **never** re-resolved, because in both the checkout at
the cwd is the session's own repo and stepping out of it would report the
wrong one:

- a **linked worktree**, which shares its main checkout's git common dir —
  otherwise every worktree-isolated agent would report its main checkout;
- a **declared containment**, where the outer repo ignores the child via a
  `.gitignore` (a portfolio root's `/*/*`) or tracks it (a submodule, a
  committed subtree) — otherwise every pack in a portfolio would report the
  portfolio's branch and PRs.

The ignore *source* decides: `.gitignore` is repo content, while
`.git/info/exclude` and a global `core.excludesFile` are private to one
checkout, and the usual reason a line lands there is to stop an accidental
nested clone showing up in `git status` — the very state this resolution
exists to correct.

`GIT_CONFIDENCE=low` on `workspace-root` is a **caveat, not an error**:
`STATUS` stays `OK`. The rows describe a real repository — the workspace one —
but a session genuinely working *in* the nested checkout is served the outer
repo, so the reading is not certain.

`PRS_SCOPE` / `PRS_CONFIDENCE` mirror the git verdict — the `gh` calls run with
the same resolved cwd. `PRS_SCOPE=none` means **there is no scoped PR answer**,
which arises two ways: `GH_READY=false`, so the call never landed (an unqueried
zero is not a zero); or `GIT_SCOPE=none`, so there is no repo to scope it to.
`GH_READY` distinguishes them, and only the first makes `PR_COUNT` a fabricated
zero.

**Scope.** Only `GIT` and `PRS` re-resolve. `PROJECT_DIR` still reports where
the session stands and the taskwarrior ladder keeps its own slug resolution; and
the two `--with-*` sections still read the checkout at `PROJECT_DIR` — `COMMITS`
lists that checkout's log, `BLUEPRINT` reads its `docs/blueprint/`. So on the
`workspace-root` rung those two describe the nested checkout while `GIT` and
`PRS` describe the outer repo. Both sites carry a comment saying so.

#### A workspace root of several checkouts (#3435)

A cloud session's working directory is often a workspace root holding sibling
checkouts (each attached repository is cloned there), and is not itself a repo,
so `GIT` says `IN_GIT=false` and `PRS` says `GH_FAIL_REASON=no-remote`. When the
cwd is not in a repo, the full digest therefore also surveys every **direct
child directory that is the top of its own checkout**, dot-directories included:

| Section | Where | Rows |
|---|---|---|
| `CHECKOUTS` | After `GIT` (no network) | `CHECKOUT_COUNT`, `CHECKOUT_TRUNCATED`, and per checkout `CHECKOUT_<n>_DIR`, `_REPO` (`<owner>/<repo>` from origin, empty when unresolvable), `_BRANCH`, `_DIRTY`, `_UNPUSHED`, `_BEHIND` |
| `CHECKOUT_PRS` | Last, after every other section | Per checkout `CHECKOUT_<n>_GH_READY`; on `false`, `_GH_FAIL_REASON` (and `_GH_FAIL_DETAIL`, same vocabulary as the top-level pair); on `true`, `_PR_COUNT` and `_PR_<m>_NUMBER` / `_STATE` / `_TITLE` / `_URL` / `_STALE_DAYS`, the `--author @me` and `--head <branch>` lists unioned |

Every row is prefixed `CHECKOUT_<n>_` so a line-wise reader taking the first
`^KEY=` match still gets the top-level `GIT` / `PRS` value. Numbering follows the
directory names in C collation. At most 8 checkouts are surveyed, because each
costs two `gh` calls; past that `CHECKOUT_TRUNCATED=true` and `CHECKOUT_FOUND=`
gives the number found. A child whose name holds a control character is skipped.
Both sections are absent when the cwd is in a repo and in `--summary` (the
SessionStart hook's 15s budget); a scan that finds nothing prints
`CHECKOUT_COUNT=0`. Taskwarrior, `COMMITS` and `BLUEPRINT` still read only
`PROJECT_DIR`.

### Availability and linkage keys (#2360)

A zero in the digest means "nothing there" only when the query behind it ran.
These keys say whether it did, and give `session-end` the identifiers it needs
to link a finding to its target without a second lookup. All are emitted by the
full digest; `--summary` carries none of them.

| Key | Section | Meaning |
|---|---|---|
| `JQ_AVAILABLE` | `TASKWARRIOR`, `BLUEPRINT`, `PRS`, `GITHUB_DRIFT` | `false` when `jq` is not on `PATH`. Every `TASK_n_` / `PR_n_` / `ISSUE_n_` row and every blueprint count in that section is then absent or an uncomputed zero |
| `TASK_AVAILABLE` | `BLUEPRINT` (already in `TASKWARRIOR`) | The `task` binary is on `PATH` — repeated so a consumer reads the blueprint preconditions from one section |
| `BPID_QUERY_OK` | `BLUEPRINT` | `true` only when the completed-`bpid` query exited 0 with a JSON array (or nothing). **`false` beside `UNDRAINED_COUNT=0` is the false zero**: an undeclared `bpid` UDA makes `task` reject the filter, and the count read as a clean "nothing to drain". Also `false` when the query was never attempted — read `MANIFEST=` / `TASK_AVAILABLE=` to tell which |
| `TRACKER_PARSE_OK` | `BLUEPRINT` | `true` only when `docs/blueprint/feature-tracker.json` parses as a JSON object (#3163). **`false` beside `TRACKER=true` is a corrupt tracker**: every tracker-derived count (`READY_COUNT`, `BLOCKED_COUNT`, `INFLIGHT_COUNT`, `UNDRAINED_COUNT`) is then an uncomputed zero and `UNDRAINED_WOS` / `INFLIGHT_WOS` are absent, not "nothing to drain". Also `false` when never probed — read `TRACKER=` / `JQ_AVAILABLE=` to tell which |
| `UNDRAINED_WOS_NO_EVIDENCE` | `BLUEPRINT` | The subset of `UNDRAINED_WOS` none of whose closed tasks carries a non-blank annotation, so a drain has no completion evidence to cite. Present only when non-empty |
| `TASK_n_BPID` | `TASKWARRIOR` | The blueprint work order a pending task is linked to, sanitised like `TASK_n_DESC`. Absent when unlinked |
| `REPO` | `GIT` | `<owner>/<repo>` of the cwd checkout's `origin`, parsed from the URL with **no `gh` call**. Always emitted in the full digest (never in `--summary`); empty when there is no origin or it is not an unambiguous GitHub `owner/repo` URL (another host, a local path, a nested path, an ssh-config alias host) |
| `REPO_CONFIDENCE` | `GIT` | Whether `origin` holds this checkout's history, from local refs only (#3450). `high`: some `refs/remotes/origin/*` ref shares history with HEAD. `low`: origin refs exist and **none** shares history, so `REPO` names a repository the checkout is not a copy of; confirm the target before filing. `unknown`: no origin refs to compare (never fetched, no origin, unborn HEAD, not a repo), which is not a warning. Full digest only; `STATUS` stays `OK` |

`UNDRAINED_WOS`, `UNDRAINED_WOS_NO_EVIDENCE` and `INFLIGHT_WOS` flatten any
tab or newline in a work-order id, so an id can never mint a second `KEY=` line.

### Task scoping is honest about its guess

The taskwarrior project slug is detected from the repo **directory
basename**, which is wrong for chezmoi source dirs, worktrees, monorepo
subdirs, portfolio checkouts, and repos cloned under another name. The
collector takes **one** all-projects `(status:pending or +ACTIVE)`
snapshot and scopes it in `jq`, so it can see that the detected slug
matched nothing while tasks exist elsewhere — and says so instead of
reporting a confident `OPEN_TASKS=0`:

| `TASK_SCOPE` | Meaning | `PROJECT_CONFIDENCE` |
|---|---|---|
| `project` | The detected (or `--project`) slug owns the count. Scoping is a **hierarchy** match, exactly like `task project:<p>`: `bluepad32` covers `bluepad32.own` but not `bluepad32-extra` | `high` |
| `remote-name` | The slug matched nothing; the **git remote's** repo name did (`PROJECT_RESOLVED=`) | `low` |
| `ancestor-name` | The slug matched nothing; an **ancestor directory's** repo slug did, and was adopted (`PROJECT_RESOLVED=`, `DETECTION=cwd-repo-basename-ancestor`) | `low` |
| `all-projects-fallback` | No slug matched; `RECENT_TASK_*` rows list tasks touched within `--recent-days` across all projects | `low` |
| `unknown` | `jq` unavailable, or the store could not be read (`TASK_STORE_REACHABLE=false`), so no scoping was possible | `low` |
| `none` | `task` unavailable | `low` |

`TASK_AVAILABLE` says only that the `task` binary is on PATH. Whether the
**store** was read is reported separately, in both the `TASKWARRIOR` section
and `--summary`, the same way `GH_READY` reports GitHub. A `.taskrc` whose
`data.location` names a missing or read-only path makes `task export` fail, and
that failure used to read as a confident empty queue:

| Key | Meaning |
|---|---|
| `TASK_STORE_REACHABLE` | `true` when `task export` exited 0 with a JSON array; always emitted |
| `TASK_FAIL_REASON` | present when `false`: `read-only` (the store sits on a read-only mount — point `rc.data.location` at a writable store), `store-unreachable` (the path is missing or unopenable), `no-cli` (no `task` binary), or `unknown` |
| `TASK_FAIL_DETAIL` | the first non-blank line of `task`'s stderr, sanitised to one row of at most 200 characters |

When the `task` binary is present but the store is unreachable, `TASK_SCOPE=unknown`
and `PROJECT_CONFIDENCE=low` even under `--project`, so `OPEN_TASKS=0` reads as
unqueried rather than empty; with no `task` binary (`TASK_FAIL_REASON=no-cli`),
`TASK_SCOPE=none`.

`DETECTION=` reports how the slug was chosen, independently of `TASK_SCOPE`:

| `DETECTION` | Source |
|---|---|
| `override` | `--project` (caller-supplied, user-asserted) |
| `declared` | A `.claude/session.json` `.project` string at the cwd or repo root. That file is repo content, so the value must be a plain single-line string — any other shape is rejected, never flattened into a slug that would match nothing and earn a confident zero |
| `cwd-repo-basename` | The directory basename (the guess); in a linked worktree, the main checkout's basename |
| `cwd-repo-basename-ancestor` | An adopted ancestor repo slug |
| `ambiguous` | No repo context |

When the detected slug owns zero tasks but an ancestor slug owns some — and the
detected slug is *asserted*, so it may not be adopted away — the collector emits
`PROJECT_AMBIGUOUS=<slug>` and `PROJECT_AMBIGUOUS_TASKS=N` (both omitted when
there is no ambiguity). Consumers render this as `0 here, N under <slug>`; it is
the one case where even a `high`-confidence zero is not a clean queue.

`OPEN_TASKS` stays an integer in every branch (consumers do arithmetic on
it); the uncertainty lives in `TASK_SCOPE` / `PROJECT_CONFIDENCE`.
`TASKS_ALL_PROJECTS` gives the denominator. An explicit `--project` is
user-asserted, so it keeps a confident zero.

#### The prefix-sibling split

taskwarrior's **CLI** `project:<p>` filter is a *prefix* match, so
`task project:comfyui list` also returns every `comfyui-nodes` task. The
collector's own scoping is narrower (exact slug + `.`-separated children),
so it never miscounts — but a slug "confirmed" at the CLI that way can
still be the wrong one, and its `high`-confidence count then reads as a
verified backlog while the real one sits in a sibling. Three keys make
the split legible:

| Key | Meaning |
|---|---|
| `OPEN_TASKS` | This scope: the slug **plus** its `.`-separated subprojects |
| `PROJECT_EXACT_TASKS` | The slug **alone** (`.project == <slug>`) — always emitted, always an integer |
| `PROJECT_PREFIX_SIBLING_TASKS` / `PROJECT_PREFIX_SIBLINGS` | What a CLI *prefix* filter would **also** have swept in, and the (up to 8) slugs it would have come from. Both omitted when the store has no such siblings |

All three are computed against the slug `OPEN_TASKS` was actually counted
under — `PROJECT_RESOLVED` when a rung above resolved one, else `PROJECT`.

`PROJECT_CONFIDENCE` drops to `low` when
`PROJECT_PREFIX_SIBLING_TASKS > OPEN_TASKS` — strict dominance, not "a
sibling exists", so a `dotfiles` beside a one-task `dotfiles-archive`
stays `high` while still naming the sibling. This downgrade applies to an
*asserted* slug too (`--project`, or a repo declaration): assertion fixes
the slug's identity, it cannot assert what the store holds. Nothing is
adopted or rewritten — the scope and the count stay the caller's.

Regression test: `scripts/tests/test-session-survey.sh` (run directly
with bash).

## Distill collector (`scripts/distill-survey.sh`)

The distill-side analogue of `session-survey.sh`. Where the capture side
surveys *repo/task state*, the distill side mines the local **session
transcript** (`~/.claude/projects/<slug>/<session-id>.jsonl`) so
`session-distill` judges instead of re-reading the whole conversation for
commands/edits and re-running `just --dump` from memory. Same contract:
**read-only** (extraction only — all writes and all *judgment*, including
naming a sequence or a rule, stay in the skill), `=== SECTION ===` /
`KEY=VALUE` output, exit-0 on empty.

Signals are chosen to reward durable workflows over TDD/debug thrash:
cross-session recurrence (a novel command recurring across **separate**
sessions), commit-bracketing (commands in the interval a `git commit`
terminates), novelty vs `just --dump`, **argument stability**, and the
exclusion of **compound/control-flow lines**. It emits a command *digest* and
commit-interval groupings — it never infers a sequence (that is judgment).

Argument stability ([#2683](https://github.com/laurigates/claude-plugins/issues/2683))
is what keeps the count honest. Candidates are normalized (quoted strings →
`<str>`, path tokens → `<path>`, bare numbers → `<n>`), so without it three
unrelated `gh api …` reads collapse into one shape scored `SESSIONS=3`. A
normalized shape qualifies only when:

| Shape | Qualifies when |
|---|---|
| No placeholder at all (`terraform apply -auto-approve`) | always — nothing varies, so it is stable by construction (`_STABLE_ARGS=literal`) |
| Contains a standalone `<str>` / `<path>` / `<n>` | at least one placeholder resolved to the **same concrete value** in ≥2 separate window sessions (that value is echoed in `_STABLE_ARGS`) |
| Contains a placeholder **embedded in a flag** (`gh pr create --title=<str>`) | never — only standalone placeholders record concrete values, so such a shape can never prove stability and is always dropped (three unrelated PR titles are not one recipe) |

`_STABLE_ARGS` lists at most three examples, sorted, so the line is
deterministic even when several arguments are stable.

Two consequences worth knowing. A commit-bracketed command seen in only one
window session now surfaces only when it is fully literal — a bracketed
`kubectl apply -f deploy/` no longer counts, because its one path proves
nothing. And a narrow window (`--window-sessions 1`) makes every
placeholder-bearing shape unstable by definition, leaving literals only.

Compound and control-flow lines — anything whose **normalized** form contains
`;`, `&&`, `||`, or a loop keyword (`until`/`while`/`for`/`do`/`done`) — are
workflows, not recipes, and are dropped from `RECIPE_CANDIDATES` (they are
`--process` material if anything). The test is on the normalized form, so a
`;` inside a quoted argument has already collapsed to `<str>` and cannot
false-positive. A single `|` pipe is *not* compound — a pipeline is one
command, and the unstable ones (`git show <path> | sed -n <str>`) are dropped
by argument stability instead.

| Flag | Adds |
|---|---|
| `--session-id <id>` | which transcript is "this session" (required — without it the collector SKIPs) |
| `--window-sessions N` | cross-session recurrence window, newest N transcripts (default 10) |
| `--window-days N` | window by age instead of count |
| `--min-sessions N` | SKIP below this many transcripts (default 1) |
| `--project-dir <path>` / `--home-dir <path>` | project root / home (transcripts live under `<home>/.claude/projects`) |
| `--summary` | coarse counts only (`RECIPE_CANDIDATE_COUNT`, `HOT_FILE_COUNT`, `PROCESS_SIGNAL`, `HAND_ROLLED_COUNT`, `TRANSCRIPT_AVAILABLE`) — used by session-end's Distill qualify gate and coverage-gap check |

Sections: `SESSION_META`, `RECIPE_CANDIDATES` (novel + recurring/bracketed
commands with `_FIRST`/`_SESSIONS`/`_NOVEL_TOKENS`/`_STABLE_ARGS`, the last
naming the repeated concrete argument — or `literal` — that let the shape
through), `HOT_FILES` (files edited ≥3× this session, exact paths),
`HAND_ROLLED` (names of scripts created under a scratch directory, and the
number of commands that wait in a `sleep` loop),
`COMMIT_INTERVALS`, `COMMAND_DIGEST`,
and `RULE_HINTS_FROM_TOOLING` (repeated permission/auth denials — the only
mechanical rule signal). Degrades to `TRANSCRIPT_AVAILABLE=false` +
`STATUS=SKIP` when no transcript is reachable, and `session-distill` falls
back to its LLM-re-read behaviour.

### Transcript sources

| `TRANSCRIPT_FORMAT` | Source | Used when |
|---|---|---|
| `claude-code` | `<home>/.claude/projects/<slug>/<session-id>.jsonl` | Always tried first |
| `pi` | The file named by `PI_SESSION_FILE` (`~/.pi/agent/sessions/--<cwd-slug>--/<ts>_<id>.jsonl`), whose line 1 is a `{"type":"session",…}` header | The Claude lookup found nothing |
| `opencode` | `opencode export "$OPENCODE_SESSION_ID"` (`opencode session export` in OpenCode 2), run in the project dir; the OpenCode adapter, or OpenCode 2 itself, sets the variable to the raw `ses_…` id | Neither the Claude lookup nor pi found anything, and `opencode` is on `PATH` |

The pi window is the sibling `*.jsonl` files in that directory, excluding any
whose header carries `parentSession`: subagent, fork and `/new` sessions share
the directory but are not separate sessions. Commands come from `bash` tool
calls; hot files from `edit`/`write` calls whose tool result has
`isError: false`, since pi records failed edits too. pi records no permission
denials, so the pi digest adds `RULE_HINTS_RECORDED=false` and emits no
per-kind `DENIAL_*` rows. A pi-format file found under the Claude projects
directory is rejected rather than parsed as Claude, and without `--session-id`
the pi header's `id` is used.

The OpenCode window comes from `opencode session list --format json -n <N>`,
which lists the project's root sessions, so subagent sessions are left out; an
export whose `info.parentID` is set is dropped as well. Each session is read
with `opencode export <id>` and must report that `id` in `info.id`. Commands
come from `bash` tool parts (`shell` in OpenCode 2) and hot files from `edit`/`write` tool parts with
`state.status` `completed`, since a failed edit is recorded with status
`error`. Every CLI call starts an OpenCode instance, so a full window costs one
start per session. A failed listing leaves the current session as the whole
window. The OpenCode digest also carries `RULE_HINTS_RECORDED=false`, and
without `--session-id` the OpenCode id is reported.

Test seams: `DISTILL_SURVEY_PROJECTS_DIR`, `DISTILL_SURVEY_JUST_BIN`, `DISTILL_SURVEY_OPENCODE_BIN`, `PI_SESSION_FILE`, `OPENCODE_SESSION_ID`.
Regression test: `scripts/tests/test-distill-survey.sh` (run directly with
bash).

## Coverage-gap register (`scripts/coverage-gap-register.sh`)

`session-end` checks on every run for operations done by hand that no skill
covers. `session-distill` records each one as a comment on a single standing
issue, the open `epic` whose title starts with `Coverage gaps:` in the
repository `plugin.json` names. The same `gap:` slug from two distinct runs
prints `PROMOTE_READY=true`. The script never creates an issue.

| Call | Does |
|---|---|
| `--list` | Prints `GAP_n=<slug>\|<runs>\|<open or resolved>\|<operation>` |
| `--record <file> --session-id <id> --deny-file <file>` | Scans the record with `check-issue-draft.sh --audience public`, checks the owner, then posts one comment per run. A deny file that is unreadable or lists no term is refused |
| `--approved` | With `--record`: the user selected this record, so the owner rule and scan warnings no longer hold it back. A scan error still blocks |

The owner rule is read from the calling repository's remotes: unless every one
is on github.com under the register's owner, the record comes back as
`OUTCOME=DEFERRED` and nothing is sent. If you use this plugin outside its
author's repositories, that is every record, so nothing is posted unasked. The
posted run key is a hash of the session id. Outcomes and exit codes are in the
script's header.

Test seam: `COVERAGE_GAP_GH_BIN`. Regression test:
`scripts/tests/test-coverage-gap-register.sh` (run directly with bash).

## Promotion push (`scripts/promote-push.sh`)

The last step of `session-distill`'s `[PROMOTE]` hand-off. It refuses a branch
with no commit over its base, changes outside a commit, and a default branch.
Otherwise it pushes, opens the PR (or reuses the branch's open one), and compares
the PR's head and commit count with the clone's. `CLONE_REMOVABLE=true` is printed
only when both match and the script finds no other work in the clone: unpushed
branches, commits only a local tag reaches, local tags on a file or tree, stashes, linked worktrees, nested git
repositories, and gitignored files other than caches. A commit that only the reflog
reaches is not reported. Outcomes and exit codes are in the script's header.

Test seam: `PROMOTE_PUSH_GH_BIN`. Regression test:
`scripts/tests/test-promote-push.sh` (run directly with bash).

## Confirmation-gate convention

Every write that needs confirmation asks through **AskUserQuestion**, never a
freeform "Apply? (y/n)" text question. Under `session-end`, reversible writes run
without one. Ending the turn to wait for a
typed y/n fires Stop hooks, which can inject content between the
question and the answer — the exact race that motivated this plugin's
consolidation.

## Dependencies

- `task` (Taskwarrior 2.6 or 3.x) — primary capture destination; skills degrade
  gracefully when absent
- `git`, `gh` — git state and GitHub passes
- `jq` — hook input parsing

## License

MIT
