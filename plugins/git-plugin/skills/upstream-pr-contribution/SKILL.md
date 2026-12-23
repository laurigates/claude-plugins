---
name: upstream-pr-contribution
description: "Opening or updating a pull request against a repository you do not own. Use when opening or pushing to one: read CONTRIBUTING.md in full, run the branch preflight, meet the gates bots enforce."
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/scripts/upstream-pr-preflight.sh *), Bash(gh api *), Bash(base64 *), Bash(gh pr view *), Bash(gh pr checks *), Bash(gh pr create *), Bash(git diff *), Bash(git log *), Agent, Read, Grep, Glob, TodoWrite
created: 2026-08-06
modified: 2026-12-23
reviewed: 2026-09-12
---

# Read CONTRIBUTING.md in Full Before an Upstream PR — the Gates Live Below the Fold

Before opening a PR against a repo you don't own, read **all** of
`CONTRIBUTING.md` and the **PR template**, not the first screenful. The
welcoming "here's what we merge" list is at the top; the *gates* — the
requirements that get a PR auto-closed by a bot — are typically 150+ lines
down, past the local-dev setup. A `head -60` read looks like due diligence and
misses them entirely.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| About to open a PR against a repo you don't own | Opening a PR in your own repo → `git-pr` |
| Writing the description for that PR | Scoping the work from the upstream issue thread → `git-issue-scoping` |
| A bot flagged the PR within a minute of opening | The fork has diverged and the commit won't rebase cleanly → `git-upstream-pr-diverged` |

## The two gate classes a truncated read misses

| Gate | What it demands | Failure mode |
|---|---|---|
| **Issue-first policy** | An issue must exist *before* the PR, linked via `Fixes #N` / `Closes #N` in the description | A bot comments "no linked issue"; PR blocked or closed without review |
| **Prose-style rules** | Short, plain-voiced descriptions written in your own words | *"If you paste a large clearly AI generated description here your PR may be IGNORED or CLOSED"* — no bot catches this; a human just stops reading |

The second is the one that doesn't announce itself. Compliance bots check for
a linked issue and for template sections; **nothing** flags an
AI-shaped wall of text. It costs you the maintainer's attention silently, and
green checks give false reassurance that the PR is in good shape.

## The check — two API calls, before writing anything

```sh
gh api repos/<owner>/<repo>/contents/CONTRIBUTING.md --jq .content | base64 -d
gh api repos/<owner>/<repo>/contents/.github/pull_request_template.md --jq .content | base64 -d
```

Read both **to the end**. Grep is not a substitute — you don't know the
section names in advance (`Issue First Policy`, `No AI-Generated Walls of
Text`, `General Requirements` are not terms you'd think to search for).

Also check for enforcement automation, which sets the clock you're working
against:

```sh
gh pr view <n> -R <owner>/<repo> --json comments --jq '.comments[]|"\(.author.login): \(.body[0:200])"'
gh pr checks <n> -R <owner>/<repo>
```

## Preflight the branch — before opening and before every push

Run the preflight on the branch as it will be submitted. It reads
`git diff <base>...HEAD`, never the working tree:

```sh
bash "${CLAUDE_SKILL_DIR}/scripts/upstream-pr-preflight.sh" --base upstream/<branch> --body pr-body.md --contributing CONTRIBUTING.md --repo <owner>/<repo> --config ~/.config/upstream-preflight/<owner>__<repo>.ini
```

| Section | Catches | On a hit |
|---|---|---|
| `COMMITS` | commits from another feature riding along; a diff over `--max-lines` (400) | Rebuild the branch from the intended commits, or split |
| `BASE` | a base that moved on; CONTRIBUTING asking for `develop`/`dev` | Rebase; retarget before opening, not weeks later |
| `ISSUE_FIRST` | an issue-first policy with no `Fixes #N` in the body | Open the issue first |
| `EOL` | files whose diff shrinks under `--ignore-cr-at-eol` | Restore the original line endings |
| `LAYER` / `NAMES` | platform `#ifdef`s, HAL calls, board or product names in shared directories | Move the code behind the platform layer; drop the name |
| `COMMENTS` | added comments with "best-effort", "mirrors", "assumption", "TODO tune" | Rewrite to what the code does now; plans go in the PR text |
| `CLAIMS` | `` `names` `` in the body that the diff never mentions (`NOT_IN_DIFF`, counted); the base branch and names from `.github/workflows/*` are listed as `CONTEXT_NAME` and not counted | Check each `NOT_IN_DIFF` claim against the diff; rewrite the body |
| `OPEN_PRS` | more than `--max-open` (2) of your PRs already open in the repo | Wait for a reply, or combine |

Every finding is a candidate. A hit in `COMMENTS` may be a true statement worth
keeping; a miss in `CLAIMS` may be a name the diff spells differently. Judge
each one, then re-run until only judged candidates remain.

The per-repo config (`[shared]`, `[layer]`, `[names]`, `[names_from_dirs]`,
`[phrases]`) lives outside the upstream checkout, since the repo is not yours
to commit to. `fixtures/ironos.ini` is a worked example.

## After a split, rebase or amend — rewrite the description

A description edited across reworks keeps sentences about code that left the
branch. Text written for a larger change also survives a split into the smaller
PR: board names, references to sibling work, notes for hardware the split never
touches.

1. Write the description again from `git diff <base>...HEAD`; do not patch the old one.
2. Run the preflight; `CLAIMS` lists the names to verify.
3. Run one cold read (`agent-patterns-plugin:cold-read-gate`) with **only** the
   final diff, the description and CONTRIBUTING.md, persona "the maintainer of
   this repository reviewing a PR from a stranger". Ask two questions: does the
   description claim anything the diff does not do, and does anything in the
   diff or text refer to code, boards or work outside this diff? That reader
   returns verdicts, so run it on Opus, not haiku
   (`agent-and-tool-selection.md` § cold-read exception).

> Evidence (2026-12, `Ralim/IronOS#2262`): a driver split out of a T90 bring-up
> claimed a clock-stretch change the diff no longer made, guarded shared code
> with `#ifndef N32L40X`, and named the T90 in a device-independent driver. The
> review flagged all four in one pass. `lamaalrajih/kicad-mcp#19` shipped two
> runtime breaks for the same reason.

## Pace PRs to one repository

Open the next PR to a repository after the maintainer has answered the last
ones, and combine related changes into one. A burst reads as noise, and the
maintainer closes PRs in bulk without reviewing them.

> Evidence (2026-12 audit of 190 upstream PRs): `hacksider/Deep-Live-Cam` got 31
> PRs in about two days; 7 merged, 24 closed, most without a stated reason, and
> the maintainer asked to "combine your Pull requests into few based on
> category". `ynqa/jnv` holds 8 open PRs with no maintainer reply.

## Check the outcome, not the reaction

The contribution gates cover the PR's form; this one covers the evidence for
the fix. When the fix changes what a device, service or external system does,
name the observable that shows the **outcome** (a reading, a stored value, an
output file, a returned field) and check it before opening the PR. A reaction
is not that observable: the device moved, the endpoint returned 200, the
command exited 0. Each says the system accepted the input, not that it did the
intended thing.

If the outcome cannot be observed yet (no hardware at hand, no access to the
service), open the PR with `gh pr create --draft` and say in the description
which observable is still unchecked.

> Evidence (2026-11, `fablabnbg/inkscape-silhouette#405`): a cutter sent a new
> blade-depth command reported `moving` for 10 s, which was read as "the command
> works", and the issue and PR were filed. The blade's own depth indicator later
> showed it landing at 9, then 6, for a requested 1. The PR went back to draft,
> and a second commit added the tool-select command the depth needed.

## Writing the description

- **Fill the template verbatim** — same headings, same order, checkboxes
  ticked. Several repos auto-reject on missing sections.
- **Halve it, then halve the framing.** Keep: what broke, the change, the
  non-obvious implementation details, and the verification output. Cut:
  restated context the maintainer already has, bolded lead-ins on every
  paragraph, exhaustive rationale sections, "Scope"/"Notes" appendices.
- **Verification is not optional prose** — most templates ask *how you
  verified it works* and *how a reviewer reproduces it*. Paste the actual
  output (a runner log excerpt, a before/after command), not a claim.
- **When the design is debatable, offer the choice.** Name two options and
  the trade-off, and let the maintainer pick (the 2026-12 audit found this
  worked on `fablabnbg/inkscape-silhouette#404`).
- **File pre-existing problems separately.** A bug noticed on the way goes in
  its own issue, not in the PR (`Comfy-Org/registry-web#272`).
- The house style for a portfolio-internal PR body (detailed, sectioned,
  evidence-heavy) is **wrong** for an upstream one. Different audience,
  different budget for your words.

### When the template restricts LLM-written text

Some templates or CONTRIBUTING files ask contributors not to use an LLM to
write the PR. The user's own review and edit is what that rule protects, so
Claude still drafts the body for the user to verify:

- Write the body to a file (`pr-body.md`) in the user's style, then run
  `prose-plugin:prose-check` on it and one Opus cold read
  (`agent-patterns-plugin:cold-read-gate`, maintainer persona as in
  [After a split, rebase or amend](#after-a-split-rebase-or-amend--rewrite-the-description)).
- Leave any attestation checkbox unticked ("I have manually audited the
  code", "I wrote this description"): ticking it is the user's statement.
- Hand over the file and the command for the user to run after editing,
  instead of opening the PR:
  `gh pr create -R <owner>/<repo> --head <fork-owner>:<branch> -F pr-body.md`

> Evidence (2026-12, `Ralim/IronOS#2276`): the template said "Do NOT use the
> LLM to write the PR", and Claude first returned an empty template. The user
> asked for a draft to verify; prose-check fixed two candidates and the cold
> read caught an unexplained byte count and an unticked attestation box.

## Bots enforce on a deadline

Compliance bots comment within ~60s of opening and frequently carry a hard
timer (*"address the above within 2 hours, or it will be automatically
closed"*). So **check the PR's comments shortly after opening it** rather than
walking away — an upstream PR is not done when `gh pr create` returns.

Fixing compliance re-runs the checks; the original bot comments **stay on the
thread** and are not retracted. The checks, not the comments, are the live
signal — read `gh pr checks`, and note the newer run id.

> Evidence (2026-07, `anomalyco/opencode#39147`): I read the first 60 lines of
> CONTRIBUTING.md, concluded the PR "fits their bug-fixes category", and opened
> it. Two bots fired in 60 seconds — missing linked issue, missing template
> sections, 2-hour auto-close. Line 180 held an Issue First Policy; line 204
> held "No AI-Generated Walls of Text", which the original description was a
> textbook instance of. Recovered by opening issue #39163 and rewriting to the
> template at roughly half the length, but the *style* violation would have
> cost the PR its reading regardless of the green checks.

## Relationship to sibling rules

- `~/.claude/rules/read-issue-thread-before-contributing.md` — read the issue
  *thread* before scoping the work. This rule is the next step: read the
  *contribution gates* before opening the PR. Both are "go to the primary
  source, and don't stop at the summary."
- `agent-patterns-plugin:harness-tool-errors` (Read refuses >25000 tokens;
  page with offset/limit) — the mechanical habit that causes this: truncating a
  long doc and treating the excerpt as the whole.
- `github-metadata-hygiene.md` — the metadata checklist for repos *we* own;
  upstream repos impose their own, stricter, and enforced by bot.

## Rationale

The asymmetry is stark: reading two files to the end costs one minute, and
skipping it costs a bot-blocked PR on a countdown, a scramble to open a
retroactive issue, and — worse, because nothing reports it — a description
written in exactly the register the maintainers said they ignore. The top of
CONTRIBUTING.md is marketing; the bottom is the contract.
