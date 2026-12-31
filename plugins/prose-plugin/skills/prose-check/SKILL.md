---
created: 2026-08-27
modified: 2026-12-31
reviewed: 2026-12-24
name: prose-check
description: "Self-evaluate outward-bound prose against the house rubric — the three tics, end-on-the-fact, TL;DR footer. Use when drafting a PR body, issue body, doc, rule, or commit body before it ships."
args: "[path to the draft] [--kind doc|answer|ticket|email|letter]"
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/scripts/prose-check.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/install-prose-tools.sh *), Read, Edit, Grep, Glob
argument-hint: <path to the draft> [--kind doc|answer|ticket|email|letter]
---

# /prose:check

Run a draft through the house prose rubric before it ships.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| A PR body, issue body, doc, rule, or commit body is drafted and about to ship | The text is already written and just needs shortening — use `prose-distill` |
| Checking whether a draft carries the three tics `communication.md` says to cut | Turning notes into a plan — ask for the plan, no skill needed |
| A long answer needs a TL;DR (ELI5) footer decision | The artifact must survive a zero-context reader — use `agent-patterns-plugin:cold-read-gate` |
| Wording a ticket body in the neutral register | Assembling the GitHub issue itself — use `git-plugin:github-issue-writing` |

Not for chat responses that never hit a file — there is nothing to lint. Draft
to a file first if you want the check.

## The Rubric This Encodes

`~/.claude/rules/communication.md`, the marketplace author's global rule, is the
canonical source; it does not ship with the plugin, so this skill restates what
it asks for. It names three forms to cut on sight:

| Form | Shape |
|---|---|
| **Chiasmus / mirrored clauses** | A-not-B, B-is-A — content mirrored across a pivot |
| **Significance-assertion** | telling the reader the fact matters instead of stating it |
| **Aphorism / general maxim** | a sentence that would work as a standalone epigram |

The tell is **position plus shape**: the sentence lands at the end of a
paragraph or section, *and* it generalizes past the specific claim.

Everything under `styles/House/` and in `scripts/` is a **derived encoding** of
that rule, not a second source of truth. Each rule file carries a `link:` back
to the rule that owns its criterion. A maintainer check in the marketplace's
source repository, `check-prose-house-style.sh` (it does not ship with the
plugin), pins the derived copy against drift.

## The Rubric Is Register-Blind

`communication.md` governs everything written in the user's voice or on their
behalf, and its fix is **end on the fact**. That is right for a PR body and
wrong for a letter, where the same discipline reads as cold. The checker has no
notion of a target register, so `STATUS=OK` does not mean "good" — it means
"no flourish".

For a letter the default config inverts the signal. Measured 2026-12-22 on three
cold-contact drafts:

| Draft | `--kind doc` | `--kind letter` |
|---|---|---|
| clinical version, which the reader found cold | `ISSUE_COUNT=0` | — |
| warmed version, which the reader accepted | `ISSUE_COUNT=6` | `ISSUE_COUNT=0` |

All six hits were the warmth itself: `write-good.So`, `TooWordy` on "it was" and
"it is", `House.Filler` on "rather" in "I'd rather know than assume". Cutting
them is how the draft gets back to the version that was rejected. `--kind letter`
exists for that case; the three tics still fire under it (fixture:
`fixtures/letter-tic-control.txt`).

The general rule, which holds for every kind: **a clean run is not evidence the
prose achieves its purpose.** It is evidence of the absence of one specific
failure. Judge the draft against who will read it, then read the findings.

## Execution

```bash
bash ${CLAUDE_SKILL_DIR}/scripts/prose-check.sh --kind doc path/to/draft.md
```

| Flag | Effect |
|---|---|
| `--kind doc` | default; the three tics plus token, AI-tell and grammar layers |
| `--kind answer` | adds the TL;DR (ELI5) footer check for a complex answer |
| `--kind ticket` | PR and issue bodies: the three tics and the `House` rules only. No write-good, proselint, AI-tell or harper hits, so a doubled word or a grammar slip is not reported; use `--kind doc` for those |
| `--kind letter` | prose written TO A PERSON — cold contact, a note to a stranger, condolence, apology. Keeps the three tics, `ThroatClearing` and the defect rules; drops the terseness rules (`House.Filler`, `House.Hedge`, `write-good.So`, `TooWordy`, `Weasel`, `proselint.Hedging`, `Very`, `Apologizing`) and five AI-tell rules. Explicit only |
| `--kind email` | scores only the author's text in a plain-text mail draft: skips the leading header block (to the first blank line, folded lines included), the `On <date>, X wrote:` attribution, lines starting with `>`, and everything after a `-- ` signature line. Line numbers still match the draft. Explicit only, never auto-detected |
| `--long-words N` | paragraph-final sentence word threshold (default 40) |
| `--strict` | exit 1 when any candidate is found |

A missing or too-old `vale` or `harper-cli` is installed before the run: the
pinned GitHub release goes into `~/.local/bin` (`PROSE_TOOLS_BIN` overrides),
on Linux and macOS, x86_64 and arm64. `PROSE_CHECK_AUTO_INSTALL=0` turns that
off. To install or check the tools on their own:

```bash
bash ${CLAUDE_SKILL_DIR}/scripts/install-prose-tools.sh --check
bash ${CLAUDE_SKILL_DIR}/scripts/install-prose-tools.sh
```

Read the rollup first — `=== PROSE CHECK ===` carries `STATUS=` and
`ISSUE_COUNT=`. Only open the per-layer sections when the count is non-zero.

## Reading the Output — Candidates, Not Verdicts

**Every line the script emits is a sentence to judge, not a defect to fix.**
Whether a mirrored clause is a chiasmus, or a general statement is an aphorism,
is irreducibly a judgment call. The deterministic layers exist to narrow the
candidate set so that judgment lands on a handful of flagged sentences instead
of a whole document.

Two consequences worth internalising:

- **A hedge carrying real uncertainty is a true negative that still shows up
  here.** `communication.md` is explicit: hedges that carry real uncertainty,
  stated caveats, and explicit noise floors all stay — they are information.
  Do not strip a `Hedge` hit reflexively.
- **A document that discusses filler words will be flagged for containing
  them.** `prose-distill/SKILL.md` scores weak-word hits because listing filler
  words is its subject matter. That is not a defect in the document or in the
  check.

Verdict types the script layer emits:

| `TYPE=` | Means |
|---|---|
| `significance_assertion` | paragraph-final sentence carries a portentous noun from the rule's own list |
| `chiasmus` | paragraph-final sentence has a negation plus content mirrored across a pivot |
| `aphorism` | paragraph-final sentence restates its own subject in the predicate |
| `long_final_sentence` | paragraph closes on a sentence at or above the word threshold |
| `long_sentence` | any sentence at or above the threshold — position-independent |
| `missing_tldr_footer` | `--kind answer` only; complex enough to warrant a footer, none present |

## Fixing What You Confirm

`communication.md` gives the fix in one line: **end on the fact.** State the
mechanism or the number and stop. If the significance genuinely is not obvious
from the fact, add one plain clause — never a mirrored or generalizing one.

The script never rewrites. It locates; you decide.

## Hook

`plugins/hooks-plugin/hooks/prose-house-style-nudge.sh` runs the same check
automatically after a `Write`/`Edit` of a `.md` file and before a pull request
or issue is created with `gh`. It ships in `hooks-plugin`, **never blocks**, and
is opt-in behind `CLAUDE_HOOKS_ENABLE_PROSE_CHECK=1`.

## Agentic Optimizations

| Context | Approach |
|---|---|
| One draft file | `bash ${CLAUDE_SKILL_DIR}/scripts/prose-check.sh --kind <kind> <file>`; read the rollup, open sections only if `ISSUE_COUNT` > 0 |
| Many files | pass them all in one invocation — the script batches and reports per file |
| Tool missing | the run installs it; if `*_AVAILABLE=false` remains, read `*_INSTALL_REASON=` before concluding a document is clean |
| Pre-commit / CI | add `--strict` to turn candidates into a non-zero exit |

For the three-layer architecture, the optional-tool/binary-discovery behaviour,
and the vale/segmenter mechanics that bite when adding a House rule, see
[REFERENCE.md](REFERENCE.md).
