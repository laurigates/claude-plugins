# Behavioral Cue Registry

Hand-maintained audit table of all hook-based behavioral cues in the
repository, mandated by ADR-0017 (Risks table: "Registry doc lists all
cues, events, dedup keys for audit"). Update this table whenever a new
cue hook is added, modified, or removed.

A future generator could produce this from `*/hooks.json` files by
scanning for hooks whose scripts match `*-cue.sh` or `*-nudge.sh`; for
now this file is hand-maintained.

## Cue Registry

| Hook script | Plugin | Event | Matcher | Channel | Dedup key | Trigger summary |
|---|---|---|---|---|---|---|
| `plugins/blueprint-plugin/hooks/blueprint-structural-cue.sh` | `blueprint-plugin` | `PostToolUse` | `Edit\|Write` | `decision:block` + `continueOnBlock` | `~/.cache/blueprint-structural-cue/<session_id>` | Manifest edit (`plugin.json`, `marketplace.json`), public-symbol/export line, TS `export interface/type`, exported Go/Rust types, route registration, or schema/IDL files (`*.proto`, `*.graphql`, `openapi*`) — widened by #1616. **The payload-grep signals require a source extension** (`js jsx mjs cjs ts tsx mts cts rs py pyi go`) — without that guard prose containing "export " fired the public-API cue (#2336); the path/basename signals stay extension-free. Excludes `docs/adrs/**`, `docs/prds/**`, and the harness session scratch tree (`{/tmp,/private/tmp,/var/folders/*}/claude-*/…`). Silent in a project with no `docs/blueprint/manifest.json` (#3799). Bypass: `BLUEPRINT_SKIP_HOOKS=1`. |
| `plugins/codebase-attributes-plugin/hooks/attributes-health-cue.sh` | `codebase-attributes-plugin` | `SessionStart` | `""` (all) | `additionalContext` | `~/.cache/attributes-health-cue/<session_id>` | `.claude/attributes.json` present in project root. |
| `plugins/session-plugin/hooks/session-end-nudge.sh` | `session-plugin` | `Stop` | _(none)_ | `decision:block` | `~/.cache/claude-session-end-nudge/<session_id>` | ≥6 genuine user turns + wind-down phrase in the latest genuine user message (harness-injected user-role lines excluded) + assistant's last message is not a question or next-step proposal (#3180) + distillable surface (taskwarrior or `.claude/rules/`/justfile). Skips when session-wrap/end/distill skill already in transcript. No per-task cue: the taskwarrior state-sync line (#1618) was dropped in #2360 (C8), since the offer already names updating the tasks the session touched. |
| `plugins/code-quality-plugin/hooks/code-quality-preflight-cue.sh` | `code-quality-plugin` | `PostToolUse` | `Edit\|Write` | `decision:block` + `continueOnBlock` | `~/.cache/code-quality-preflight-cue/<session_id>` | Public-symbol line, manifest (`plugin.json`, `marketplace.json`, `package.json`, `Cargo.toml`, `pyproject.toml`) — except an Edit whose old and new strings differ only in version tokens (`=1.1.5` → `=1.1.6`, `>=3.9` → `>=3.12`; #3627) — or payload ≥50 lines; excludes docs/tests/lockfiles. **Second suppression layer — sequence debounce (#2272):** silent when another Edit/Write to the **same file** landed within `CODE_QUALITY_PREFLIGHT_CUE_DEBOUNCE_TTL` seconds (default 120; `0` disables). Recency markers live under `<cache-dir>/.edits/<session_id>/<file-key>` — a *second* cache path this hook writes, distinct from the dedup key on the left — and a debounced edit **does not consume** the once-per-session budget, so the session's one cue lands on a settled edit. **Cache hygiene:** a *third* artifact, `<cache-dir>/.last-sweep`, gates an at-most-hourly prune of markers untouched for `CODE_QUALITY_PREFLIGHT_CUE_MARKER_TTL` minutes (default 1440); unlike the debounce knob, `0` is **rejected** rather than treated as "disable" (it would mean "prune anything a minute old" and disarm live debounces). Both layers fail open, as does cache-path resolution — an unset `HOME` falls back to `${TMPDIR:-/tmp}` rather than aborting the tool call. |
| `plugins/session-plugin/hooks/session-spinup-nudge.sh` | `session-plugin` | `SessionStart` | `""` (`startup\|resume` only) | `additionalContext` | `~/.cache/claude-session-spinup-nudge/<session_id>` | Uncommitted changes, unpushed commits, or open taskwarrior tasks for the project at session start. Pre-ADR-0017; included for completeness. |
| `plugins/hooks-plugin/hooks/bash-antipatterns-teach.sh` | `hooks-plugin` | `PostToolUse` | `Bash` | `updatedToolOutput` (object, merged into `.stdout` — #2275) | `${TMPDIR}/claude-bash-teach-seen/<session_id>` | Soft-teach antipatterns: `cat file`→Read; `head`/`tail file`→Read with offset/limit; `find -name` without discovery flags→Glob; standalone `grep`/`rg`→Grep; `ls *glob*`→Glob. Opt-in: no-ops unless `CLAUDE_HOOKS_ENABLE_BASH_ANTIPATTERNS_TEACH=1`. Pre-ADR-0017; included for completeness. |

## Collision Audit

Two rows fire on `PostToolUse` with matcher `Edit|Write`:

| Cue | Detection focus |
|-----|----------------|
| `blueprint-structural-cue.sh` | Manifests and public-symbol export lines |
| `code-quality-preflight-cue.sh` | Large or structurally significant edits |

Both hooks may fire on the same edit event. Mitigations:

- **Disjoint per-session dedup keys** — each hook maintains its own marker
  file under a different cache path; firing one never suppresses the other.
- **Idempotent fire-once markers** — each cue fires at most once per session
  regardless of how many overlapping edits occur.
- **Same channel, independent state** — as of issue #2275 **both** hooks emit
  `decision:block` + `continueOnBlock`. (`blueprint-structural-cue.sh` formerly
  used `updatedToolOutput`, which is validated against the tool's own output
  shape; Write/Edit has no free-text field there, so the cue was silently
  discarded and the hook was a no-op.) The earlier "different channels, they do
  not interfere" argument no longer holds and is **not** what makes co-existence
  safe. What does: the two hooks share no state — separate cache paths, separate
  fire-once markers — and each carries `continueOnBlock: true`, so neither ends
  the turn and neither can suppress or be suppressed by the other.
- **Cross-plugin hook order is not guaranteed** — the harness may run the two
  hooks in any order; neither assumes the other has or has not fired.

**The cost of the channel change, stated plainly:** a single `Edit`/`Write` that
touches a manifest can now produce **two** `decision:block` cues in one turn,
once each per session. Both continue the turn, and both are hard-capped at one
firing per session, so the worst case for a whole session is two cue messages.
But this channel reads to users as an alarming "blocking error" on a routine
write — the friction behind #1730 and #1825 — so doubling up on one edit is a
real UX change, not a neutral refactor. Both reasons open with
`Advisory (edit applied):` (#3799), so the model reads the cue as advice on an
edit that landed; the harness label itself is unchanged. Watch for cue fatigue; if it materialises,
merge the hooks or add an explicit mutual-exclusion guard (a shared marker one
hook checks before firing).
Authors of future `Edit|Write` PostToolUse cues should document their detection
logic here before merge.
