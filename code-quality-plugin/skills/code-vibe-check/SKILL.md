---
created: 2026-12-01
modified: 2026-12-01
reviewed: 2026-12-01
allowed-tools: Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/vibe_metrics.py *), Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/vibe_score.py *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/calibrate.sh *), Bash(git show *), Bash(git log *), Read, Grep, Glob
args: "[PATH] [--lang <rust|python|ts>]"
argument-hint: "[PATH] [--lang LANG]"
description: "Score how AI-generated a repo looks and how well it is engineered, on two axes with a fixed rubric. Use when asked how vibecoded a project is, or vetting a repo before depending on it."
name: code-vibe-check
model: opus
---

# Vibe Check

Rate a repository on two independent axes with a fixed rubric:

| Axis | Question | High means |
|---|---|---|
| **Provenance** | How generated does the code look? | strong generation signal |
| **Control** | How well is it gated, tested and structured? | well engineered |

The two axes are scored separately because they do not move together. Code can be
heavily generated yet strictly gated, or hand-written and untested. The quadrant the
pair lands in is the verdict; "vibecoded" means high provenance with low control.

Scripts compute every score. The model only answers a fixed checklist over samples
the scripts chose, and those answers are reported beside the scores, never folded into them.

## When to Use This Skill

| Use this skill when… | Use another when… |
|---|---|
| Asked "how vibecoded is this?" or to vet a repo before adopting it | Reviewing a diff or PR → `code-review` |
| Comparing several candidate dependencies on engineering quality | Hunting one class of defect → `code-hidden-failures`, `code-test-quality` |

## Execution

### Step 1: Measure (deterministic)

```bash
python3 ${CLAUDE_SKILL_DIR}/scripts/vibe_metrics.py "$REPO" --sample-dir "$OUT" --out "$OUT/metrics.txt"
python3 ${CLAUDE_SKILL_DIR}/scripts/vibe_score.py "$OUT/metrics.txt" --out "$OUT/scorecard.md"
```

`$OUT` is a scratch directory outside the repo. Pass `--lang` when the repo mixes
languages; the default is the language with the most files. Read `scorecard.md` first.

Two results need checking before you use them:
- `SNAPSHOT_IMPORT=1`: the first commit imported earlier work. Velocity (P1) is measured
  from the second commit onward. Say so in the report.
- Fewer than 5 commits: P1 and P3 report n/a. The history cannot speak to provenance.

### Step 2: Judgment checklist (fixed questions over script-chosen samples)

Answer each with a count, reading only the named file in `$OUT`. Quote the file:line
behind every "yes".

| ID | Sample file | Question | Report |
|---|---|---|---|
| J1 | `fallbacks.txt` (20 sites) | Does this fallback turn malformed or missing *required* input into a silent default (e.g. `parse().unwrap_or(0.0)` on file data)? | k/20 |
| J2 | `tests.txt` (8 tests) | Does the test assert a specific expected value, not only that no error occurred? | k/8 |
| J3 | `no_assert_tests.txt` | Is this a real test missing an assertion, not a detector miss (helper-delegated assert, screenshot test)? | k/n |
| J4 | `functions.txt` (top 3) | Is the function a linear stack of unrelated feature blocks, rather than one algorithm or a dispatch table? | k/3 |
| J5 | the 2 largest files whose names matched P2 | Does the header say the file holds what one release or session added? | k/2 |
| J5b | each file in `AI_TOOL_FILE_LIST` | Does it instruct agents *developing* this repo (yes), or users *of* the tool (no)? | k/n |
| J6 | the largest commit after any import | Does each changelog/release-note bullet for it map to a file the commit changed? (`git show --stat`) | k/n, or n/a |

If J3 finds detector misses, the C3 score is wrong: say so, and file the pattern as a
fix to `vibe_metrics.py` (see Limits).

### Step 3: Report

1. The scorecard table from `scorecard.md`, verbatim.
2. The J1–J6 table with counts and quoted evidence.
3. Quadrant, plus one sentence each for the strongest provenance signal and the weakest control criterion.
4. Caveats: snapshot import, thin history, `--lang` choice, any J3 detector misses.

Do not adjust a score by judgment. If a judgment contradicts a score, report both.

## Rubric

Criteria, thresholds and bands live in [rubric.json](rubric.json), the single source of
truth; `vibe_score.py` reads it. Each criterion scores 0/1/2 against `lo`/`hi`; a
criterion whose metric is missing is n/a and is left out of the maximum. Quadrant cut: 50% on each axis.

## Calibration

| Repo | Provenance | Control | Quadrant |
|---|---|---|---|
| ripgrep 13.0.0 (Rust, 2021) | 1/14 | 13/16 | hand-written, well engineered |
| requests 2.25.1 (Python, 2020) | 2/14 | 11/16 | hand-written, well engineered |
| ralph-os `cd6dac930284` (Rust, agent loop, no CI) | 8/14 | 7/16 | vibecoded |
| 10S-Comfy-nodes `c231acaaf66d` (Python, self-declared vibe-coded) | 5/14 | 4/12 | hand-written, loosely engineered — a known provenance miss |
| Ographis 0.96.9 (Rust, 2026) | 7/14 | 14/18 | disciplined AI-assisted (borderline) |

`scripts/calibrate.sh <work-dir>` clones these at the pinned refs and fails if any row
leaves its expected result. Run it after every change to the rubric or a detector.

## Limits

- **Provenance misses low-velocity generation without trailers.** 10S-Comfy-nodes says
  it is vibe-coded and has a tracked `CLAUDE.md`, yet scores 5/14. The strongest
  provenance evidence is direct (AI co-author trailers, P7); without it the axis leans on
  velocity, and a slow, prompt-by-prompt author looks human. Report provenance below the
  cut as "no evidence of generation", never as "hand-written".
- Ographis sits exactly on the 50% provenance cut: its verdict turns on one criterion.
  Report a score within one criterion of the cut as borderline.
- Five calibration repos are a small set; treat the thresholds as provisional.
- TS/JS detection is regex-only and has no calibration row.
- Tests generated by macros (`macro_rules!` templates) are skipped, not counted.
- Every detector here started out wrong on at least one control
  (custom assert macros, `${{ env.CARGO }} test`, helper-delegated asserts). Treat a
  surprising metric as a detector bug until a sample confirms it.
