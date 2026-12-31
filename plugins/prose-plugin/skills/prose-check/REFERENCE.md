# prose-check - Reference

Background on the layered architecture and the tooling mechanics that bite when
adding or debugging a House rule.

## The Three Layers

Each layer exists because of a measured limit in the previous layer.

| Layer | Covers | Why not the previous layer |
|---|---|---|
| **vale** | token shapes, doc metrics, markdown scoping | code/table/heading skipping is free from its markdown parser; it has **no ordinal scope** — "No scopes select by ordinal position" (docs.vale.sh/topics/scopes) |
| **harper** | grammar, readability, sentence length | independent segmenter; a second opinion on length |
| **script** | paragraph-final position + tic shape, TL;DR footer | the position half of "position plus shape" |
| **model** | *is* this a chiasmus? an aphorism? | irreducibly judgment |

`vale` and `harper-cli` are **installed when missing**. Before the run,
`scripts/install-prose-tools.sh` keeps a binary at or above its minimum version
and otherwise downloads the pinned release from GitHub into `~/.local/bin`.
The versions are pinned (Renovate bumps them) because sandboxes that allow
github.com release downloads often block the API that `releases/latest` needs.
vale's archive is checked against the release's checksums file; harper
publishes none. A tool that still cannot be had (offline, unsupported
platform), or a missing `uv`, is reported as `AVAILABLE=false` with an
`*_INSTALL_REASON=`, and the remaining layers still run. The PostToolUse hook
passes `PROSE_CHECK_AUTO_INSTALL=0`: its 5 s timeout cannot hold a download.

`PATH` alone does not find them. mise puts `vale` behind a shim that is only on
`PATH` in a mise-**activated** shell, and a hook shell is not one — so the
orchestrator probes the mise shim dir and the usual prefixes before giving up,
and reports the binary it settled on as `VALE_BIN=` / `HARPER_BIN=`. Without
that, a hook run on a machine with vale installed would silently drop the layer
that encodes the rubric.

harper's hits pass through `scripts/filter-harper-hits.sh` before they are
counted. It drops `SentenceCapitalization` on a Markdown list item (`-`, `*`,
`+` or `N.`, any indent) whose first token starts with `**` or a backtick, such
as `- **pre-commit:** adds …`, for every `--kind` that runs harper (#3990). harper reads the
label as a lowercase sentence start, so a ticket body of label-led bullets
otherwise yields one hit per bullet. Other rules on those lines, and the rule
on any other line, are still reported. harper-cli prints each file's basename,
so the filter is given the scanned paths to find the source line; a hit it
cannot tie to exactly one file is kept.

`--kind ticket` skips harper and the fetched vale packages, and runs
`styles/house-only.vale.ini` plus the script layer (#4249). In one session the
nudge on PR bodies listed 138 candidates, 110 of them from six write-good and
harper rules, and none led to an edit. An allowlist of the house rules also
keeps out a rule that a package bump makes noisy.

## Three Mechanics That Bite

**A vale rule can fire on nothing and look exactly like a clean document.**
`TicketPlaceholder` shipped broken once: vale **concatenates** `raw:` list
entries into a single pattern rather than OR-ing them the way it does `tokens:`,
so five patterns became one impossible regex that matched nothing. Zero alerts
from a broken rule and zero alerts from clean prose are the same output. A
`raw:` rule therefore needs **one entry with explicit alternation**, and
`tokens:` cannot substitute — it wraps each entry in `\b` word boundaries, which
`[` and `<` can never match. (Angle-bracket placeholders are unreachable
regardless: vale's markdown parser strips them as HTML before any rule sees the
text.)

`fixtures/house-rule-control.md` exists to close this off — it trips every House
rule, and the marketplace source repository's maintainer check
`check-prose-house-style.sh` (not shipped with the plugin) asserts each one
fires against it.
Do not "fix" the prose in that file. Add a tripping sentence to it whenever you
add a rule.

**The unwrapping step is load-bearing.** pysbd — and every other segmenter
benchmarked — treats a newline as a sentence boundary, and the rules tree is
hard-wrapped at ~76 columns. Without joining hard wraps first,
`communication.md` measures 78 sentences / 8.2 mean words instead of 46 / 15.2.
Those are wrong numbers that look entirely plausible, which is the failure mode
worth knowing about.

**`write-good.E-Prime` is disabled and stays disabled.** Loading `write-good`
wholesale produced 37 E-Prime alerts out of 47 total on `communication.md` — 79%
noise from one rule that flags every form of "to be". The style packages are a
**curated allowlist** in `styles/.vale.ini`, cherry-picked rule by rule. Add a
rule there only when it maps to a criterion the rubric actually states.

## The AvoidAIWriting Rules

25 rules from avoid-ai-writing (MIT) are enabled one by one, from the release zip
pinned in `Packages`. They were chosen by measurement on 289,000 words of
committed docs, PR bodies and issue bodies (#3823): none had a hit there, so none
had a false positive, and none repeats a rule already enabled. That text had
mostly passed the house rules before, so the sample does not show how often they
catch something in a fresh draft. Skill files were not in it: there, the rules
give 7 hits, 2 of them `ParentheticalHedges` on a factual "(notably …)".

- `HollowIntensifiers` stays out. `genuine` was often literal ("a genuine user
  message"), so only `genuinely` and `truly` are used, as `House.Filler` tokens.
- The word-list rules (`Tier1*`, `Tier2*`, `overuse/*`) stay out. They flag
  ordinary technical words such as "harness".
- `fixtures/ai-tells-control.md` holds one tripping sentence per rule, and
  `scripts/tests/test-prose-check-ai-tells.sh` fails when an enabled rule does
  not fire on it. CI runs it, so a Renovate bump that renames a rule is red.
- `prose-check` runs `vale sync` again when the `Packages` line changes. If that
  fails it uses the old packages and prints `VALE_PACKAGES_STALE=true`.
- `.vale.ini` and `letter.vale.ini` name the same version and the same rules; the
  letter config says `NO` where a rule would flag warmth.
