---
created: 2026-03-02
modified: 2026-12-24
reviewed: 2026-09-02
paths:
  - "**/skills/**"
  - "**/SKILL.md"
---

# Skill Quality Standards

Quality standards for maintaining effective, discoverable skills.

## Size Limits

The cost a `SKILL.md` body imposes once it loads is **tokens**, not lines. Lines are a poor proxy: across this repo `chars/line` ranges ~19–69 (a 3.6× spread), so two skills at the same line count can differ 2–3× in tokens — a 416-line file of dense tables (`configure-claude-plugins`, ~5,970 tokens) outweighs a 491-line file of prose. We therefore gate on **characters** (decoded UTF-8, not bytes), the cheapest tight proxy for tokens (~4 chars/token for English prose), and report an estimated token count (chars / 4 — the same convention used for the description budget below).

| Characters | ~Tokens | Severity | Action |
|------------|---------|----------|--------|
| ≤ 10,000 | ≤ 2,500 | OK | silent |
| 10,001 – 26,000 | 2,500 – 6,500 | WARN | ⚠️ in compliance table; review for `REFERENCE.md` / `scripts/` extraction |
| > 26,000 | > 6,500 | ERROR | ❌ blocks commit; must extract before merge |

**Anthropic's published guideline** ([skill-authoring best practices](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices)): *"Keep SKILL.md body under 500 lines for optimal performance"* — stated under a heading literally titled **"Token budgets,"** confirming lines are Anthropic's human-graspable stand-in for the real token cost. Our **26,000-char ceiling** ≈ that 500-line guidance at this repo's median line density (~34 chars/line), expressed in the tighter proxy.

**Local hard ceiling**: 26,000 chars / ~6,500 tokens (enforced by `scripts/plugin-compliance-check.sh` `check_skill_size()`).

> **Characters, not bytes** (issue [#2135](https://github.com/laurigates/claude-plugins/issues/2135)). `wc -c` counts **bytes**, and a bare `wc -m` counts characters only under a UTF-8 locale — under `C`/`POSIX` it silently falls back to bytes. Every non-ASCII character this repo uses heavily (em-dash `—`, arrows `→`, box-drawing) is 2–3 bytes, so a byte gate tightens the budget by encoding overhead alone, unevenly across skills: `parallel-agent-dispatch` measured 26,024 bytes vs 25,850 characters — an ERROR on 174 bytes of UTF-8 overhead from 87 non-ASCII characters. `check_skill_size()` therefore counts with `python3` (`len(open(f, encoding="utf-8").read())`), which is locale-independent by construction. Use the same method when checking a body by hand; `LC_ALL=C.UTF-8 wc -m` also works where that locale is guaranteed present.

`REFERENCE.md` has no size limit — it is a supporting file loaded on demand.

**Pinned bodies** (issue [#2954](https://github.com/laurigates/claude-plugins/issues/2954)). When a check, test or rule pins text in a body so it cannot move to a sidecar, add `<!-- skill-size-exception: <pinning check> -->` to the SKILL.md. `check_skill_size()` then skips the WARN and `scripts/select-split-candidates.sh` skips the skill; the ERROR ceiling still applies. The marker must name the check (an empty name keeps the WARN), and it comes out when the pin moves.

> **Why not gate on tokens directly?** Tokens are the real cost, but counting them needs Claude's tokenizer (the `count_tokens` API = network + per-file calls), too heavy for a pre-commit/CI lint. Characters track tokens tightly at near-`wc` cost. Lines are kept only as a human reference (they map to scroll length and to `head -N` partial reads), not as the gate.

## Recommended Sections

> **Demoted 2026-07-26 by [`context-engineering.md`](context-engineering.md).**
> The "When to Use" table is now **recommended where it disambiguates sibling
> skills**, and "Agentic Optimizations" is **optional**. Measurement:
> `When to Use` costs ~70K tokens across 407 skills (9.2% of all body mass) for
> guidance Anthropic's Claude 5 context-engineering post locates in the
> `description` field. See
> [`docs/benchmarks/2026-07-context-engineering/`](../../docs/benchmarks/2026-07-context-engineering/) § 5 F2.
> The lint agrees: `plugin-compliance-check.sh` `check_skill_when_to_use()`
> emits a ⚠️ recommendation and exits 0 (issue #2141) — it does not block.
> The rest of this section stands.

Two body sections that earn their tokens in the cases named:

### 1. "When to Use" Decision Table

Place immediately after the title. Helps Claude decide when to load the skill vs alternatives.

Keep it when two or more sibling skills could plausibly match the same intent —
that disambiguation is what the judges credited it for. Drop it when the
`description` already carries the trigger and no sibling competes.

```markdown
## When to Use This Skill

| Use this skill when... | Use X instead when... |
|------------------------|----------------------|
| Specific scenario A | Alternative scenario |
| Specific scenario B | Alternative scenario |
```

Make each row a contrast: put next to the scenario a look-alike request that
should go to X, not an unrelated one. Models that know a rule still misjudge
when it applies (arXiv 2612.28209), and the look-alike is where that shows. The
Tier 1.5 trigger evals (`skill-evaluation.md`) test it with the same near-misses.

### 2. Agentic Optimizations Table (optional)

Keep it where the commands are the payload (CLI wrappers). Place near the end. Provides compact commands optimized for AI workflows.

```markdown
## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick check | `tool --compact-flag` |
| CI mode | `tool --reporter=json` |
| Errors only | `tool --errors-only` |
```

### 3. Supporting File Link (if REFERENCE.md exists)

Use proper markdown link format so Claude knows what the file contains:

```markdown
For detailed X, Y, and Z patterns, see [REFERENCE.md](REFERENCE.md).
```

## Writing Style

Use **positive guidance** - describe what to do, not what to avoid. This reinforces correct patterns instead of drawing attention to incorrect ones.

| Instead of | Write |
|------------|-------|
| "Do not use broad permissions" | "Use granular permissions" |
| "Avoid ls with globs" | "Use find for file discovery" |
| "Never edit CHANGELOG manually" | "Use conventional commits to update changelog" |

## Description Quality

Descriptions must match real user intents. They are loaded into Claude's context for skill selection.

**Tool-centric** (less effective):
```yaml
description: AST-based code search using ast-grep for structural pattern matching
```

**Intent-matching, length-aware** (effective):
```yaml
description: ast-grep structural code search/rewrite. Use when matching code by AST, refactoring signatures across files, or detecting anti-patterns.
```

The example above is **140 chars**. Front-loads the tool name and the matching verbs (`structural code search/rewrite`, `matching code by AST`, `refactoring signatures`, `detecting anti-patterns`) so trigger keywords survive truncation.

### Description Checklist
- [ ] Describes what the user can accomplish (not just the tool name)
- [ ] Includes "Use when..." clause with specific scenarios
- [ ] Mentions common trigger phrases users would say
- [ ] Distinguishes from related skills
- [ ] Is a string type (non-string values cause a crash)
- [ ] Length within target band (see below)
- [ ] Trigger keywords appear in the first ~120 chars

## Description Length and the Listing Budget

Every enabled skill's `name` + `description` is concatenated into a single block that Claude Code injects into the system prompt at session start. That block is capped by two settings introduced in Claude Code 2.1.129:

| Setting | Default | What it caps |
|---------|---------|--------------|
| `skillListingBudgetFraction` | `0.01` (1%) | Total skill-metadata share of the context window |
| `skillListingMaxDescChars` | `1536` | Per-skill description truncation point |

On a 200K-token context that's ~2,000 tokens for **all** skill metadata combined; on a 1M-token context, ~10,000 tokens. Each listed skill costs ~35 tokens of XML wrapper *plus* `(name + description) / 4` tokens. Once the budget is blown, Claude strips descriptions from the overflow skills — they appear by name only, and `description`-based skill-selection silently degrades.

### Target band

| Length | Verdict |
|--------|---------|
| ≤ 150 chars | Ideal — leaves headroom and survives any per-skill truncation |
| 151 – 200 chars | OK — within budget for typical plugin loadouts |
| 201 – 300 chars | WARN — eats budget faster than it earns invocation accuracy |
| > 300 chars | ERROR — almost always rewordable; rewrite before merge |
| > 1536 chars | Truncated at runtime by `skillListingMaxDescChars` |

The previous "intent-matching" guidance produced 220-char medians across this repo. **Target ~120–150 chars** with trigger keywords front-loaded.

The length band is enforced automatically:

- `scripts/audit-skill-descriptions.py --strict-length` fails on the ERROR band (>300 chars). Wired into `.pre-commit-config.yaml` and the `Plugin: Lint skills` GitHub workflow.
- `scripts/plugin-compliance-check.sh` surfaces WARN (201-300) entries under "Recommendations" so they show up in the compliance review table.
- For a stricter local sweep that fails on WARN too, run `python3 scripts/audit-skill-descriptions.py --strict-length --warn-on-200`.
- To list current offenders without failing: `python3 scripts/audit-skill-descriptions.py --length-category WARN`.

### Front-loading trigger keywords

`skillListingMaxDescChars` truncates from the **end**, so put the words Claude needs for selection at the **start**. Order:

1. **Tool / verb / domain** (first 30 chars) — `gh workflow auto-fix`, `OAuth2 token refresh`, `kubectl rollout diagnosis`
2. **"Use when..." trigger phrases** (next ~60 chars) — concrete user intents, comma-separated
3. **Disambiguation from sibling skills** (last ~30 chars) — only if needed

| Anti-pattern | Better |
|---|---|
| `Comprehensive guide to ast-grep including installation, usage, common patterns, and integration with editor tooling for structural code search and refactoring across large codebases.` (180 chars, keywords late) | `ast-grep structural code search/rewrite. Use when refactoring signatures across files, finding AST patterns, detecting anti-patterns.` (135 chars, keywords first) |

### Shortening a description

Shorten a WARN-band description when you next edit its skill; there is no separate sweep. Pick what tells the skill apart from its siblings first, then compress:

1. Keep the capability phrase and that discriminator. They carry most of the routing signal.
2. Keep one `Use when <trigger>` clause, with the literal `Use when`. Drop further triggers and lists of frameworks or flags.
3. Change one or two skills per PR, and compare routing before and after with tasks in `experiments/skill-catalog-routing/tasks/`: one that should pick the skill, one near miss.

Four shipped descriptions went from 187-298 to 135-186 characters this way with no attributable routing loss: [`FINDINGS.md`](../../experiments/skill-catalog-routing/FINDINGS.md), last section.

### Why this matters for plugin authors

A plugin with 35 skills × 220 chars consumes ~3,100 tokens on its own — already over a default 200K-context budget before the user enables any other plugin. Tightening to 130 chars cuts that to ~1,950 tokens, leaving headroom for the user's other plugins. See [`skill-listing-budget`](https://claudefa.st/blog/guide/mechanics/skill-listing-budget) for the upstream rationale.

### `disable-model-invocation` Field

Set `disable-model-invocation: true` to make a skill user-only: Claude cannot invoke it, and its description leaves the model's context. Use it for workflows with side effects whose timing the user should control (a commit, a deploy, a message sent). A skill body must not tell the model to run a gated sibling; it recommends that the user run it (`docs/rules/pr-branch-sync.md` § Gated siblings are recommended, never delegated to).

## Model Selection

`.claude/rules/skill-development.md` § Model Selection owns the skill model table (`opus`, `sonnet` with an explicit `effort:`, `haiku` with `effort: low`, or unset) and its hard constraints. `plugin-compliance-check.sh` errors on `model: haiku` with `AskUserQuestion`, and on `model: haiku` on a `user-invocable: false` skill without `context: fork`.

## Supporting Files Pattern

```
my-skill/
├── SKILL.md           # Core instructions (≤ 26,000 chars / ~6,500 tokens)
├── REFERENCE.md       # Detailed reference (loaded on demand)
├── examples.md        # Usage examples (optional)
└── scripts/           # Helper scripts (optional)
```

### `references/` — a multi-file split for large skills

A single `REFERENCE.md` defers content but is all-or-nothing: a run that needs
one salvage routine loads every table in the file. For a large skill, split the
sidecar into a `references/` directory instead — see
[`context-engineering.md`](context-engineering.md) § Authoring rules ("Split
long skills across files") for why.

```
my-skill/
├── SKILL.md                      # Core instructions
├── REFERENCE.md                  # Thin index: one row per reference file
└── references/
    ├── <concern-a>.md
    └── <concern-b>.md
```

| Prefer | When |
|---|---|
| Single `REFERENCE.md` | The sidecar is small, or its material is read as one piece |
| `references/*.md` + index | The sidecar is large **and** different invocation paths need disjoint parts of it |

Conventions:

- **Split by the path that needs the detail, not by size.** The point is that a
  scoped run loads only its own material — an even split down the middle defeats
  it. Name each file for the consumer's situation (`failure-recovery.md`,
  `worktree-hazards.md`), not for the document's structure (`part-2.md`).
- **Keep `REFERENCE.md` as a thin index** — one row per file naming the path the
  reader is on and what that file carries. It stays the stable entry point, so
  sibling skills' links keep resolving and nothing becomes unreachable.
- **A file nothing links to is unreachable.** When a regression guard pins a
  literal in the sidecar, repoint it at the file that now owns it *in the same
  commit*, and assert the index still links every reference file
  (`.claude/rules/regression-testing.md`).
- **Cross-plugin stays a name reference.** `references/` is a relative path like
  any other — a link into another plugin's `references/` is dead for anyone who
  installed one of the two (`.claude/rules/skill-consolidation.md` § 2).

Reference implementation: `plugins/agent-patterns-plugin/skills/parallel-agent-dispatch`
(issue [#2143](https://github.com/laurigates/claude-plugins/issues/2143)).

### Point at anchors, not directions

Refer to other content by a named anchor or a file link —
``the [Subagent Routing](#subagent-routing) table``,
``[references/recipes.md](references/recipes.md)`` — not by direction (*above*,
*below*, *earlier*, *the preceding section*, *the following section*). Content
moves between files, and a reference file is read out of order: the 2026-10
split sweep moved text into `references/` and left "see above" pointing at
nothing.

The same holds for placement wording with no direction word. "Worth stating
inline", "listed here", "on this page" and "shown here" assume the sentence
still sits on the page that holds its target; write "in this table" or "in this
index" instead.

| File | Direction pointers |
|---|---|
| `SKILL.md` | Tolerated only inside one short list or step sequence in the same section ("the steps below"); everything else names its target. The ratchet counts the tolerated case too, so new text names its target |
| `REFERENCE.md`, `references/*.md`, other skill sidecars | None — these are always read out of context |

`scripts/check-positional-references.sh` enforces it, including those four
placement phrases (multi-word only; bare *inline* and *here* are not matched):
any hit in a reference file is an error, and each `SKILL.md` is held at its
count in `scripts/positional-references-baseline.txt`, so a new pointer fails
and the baseline only goes down.

### What Goes Where

| In SKILL.md (always loaded) | In REFERENCE.md (on demand) |
|-----------------------------|----------------------------|
| Installation / setup | Full configuration options |
| 5-10 most common commands | All flags and options |
| "When to Use" decision guide | Migration guides |
| Quick reference table | Advanced patterns |
| Agentic Optimizations | Editor integrations (non-primary) |
| CI integration basics | Build system integrations |

## Quality Checklist for PRs

When reviewing skill/command changes:

- [ ] SKILL.md body is under 26,000 chars / ~6,500 tokens (target: ≤ 10,000 chars / ~2,500 tokens)
- [ ] Has a "When to Use" decision table *if* a sibling skill competes for the same intent (advisory — `check_skill_when_to_use()` warns, never blocks; issue #2141)
- [ ] Has "Agentic Optimizations" table (optional; keep where the commands are the payload)
- [ ] Description matches user intents (not just tool jargon)
- [ ] Description ≤ 150 chars with trigger keywords in the first ~120 chars (see "Description Length and the Listing Budget")
- [ ] Model/effort selection follows `skill-development.md` § Model Selection
- [ ] Reference material extracted to REFERENCE.md if needed
- [ ] Supporting files referenced with markdown links
- [ ] No duplicate content with sibling skills
- [ ] Frontmatter has all required fields (name, description, allowed-tools)
- [ ] Date fields updated (modified, reviewed)
- [ ] User-invocable skills follow execution structure (see `.claude/rules/skill-execution-structure.md`)
- [ ] PR title follows conventional commit format: `type(scope): subject` (see `.claude/rules/conventional-commits.md`)
- [ ] Commit messages follow conventional commit format with plugin name as scope (e.g., `feat(git-plugin): ...`)
