# adapters/ — harness-agnostic skill discovery (ADR-0022)

A plain-TypeScript skill-discovery core over this marketplace's 400+ skills,
plus the retrieval eval harness that gates the pi/OpenCode cutovers. Foreign
harnesses (pi, OpenCode) get a `search_skills` pull tool and a per-turn
top-k push injection instead of an uncapped static listing; delivery is
always the model **reading the SKILL.md path** — skills are never copied.

Architecture: [`docs/adrs/0022-adapter-over-export-for-foreign-harnesses.md`](../docs/adrs/0022-adapter-over-export-for-foreign-harnesses.md).
`core/` + `eval/` + tests landed in
[#2089](https://github.com/laurigates/claude-plugins/issues/2089); the pi
binding (`pi/`) in
[#2090](https://github.com/laurigates/claude-plugins/issues/2090); the
OpenCode binding (`opencode/`) in
[#2091](https://github.com/laurigates/claude-plugins/issues/2091).

## Layout

| Path | What |
|------|------|
| `core/` | Indexer (marketplace scan + project-local scan + DIY frontmatter parse + compatibility filter), BM25 (Lucene IDF, k1=1.2, b=0.75), ollama `/api/embed` client (BM25 fallback), shared corpus index reader (`corpus-index.ts`), RRF fusion (k=60), L2-normalized Float32Array vector index, XDG content-hash embedding cache, shared render templates, the Claude Code variable resolver both bindings share (`claude-env.ts`) |
| `CUTOVER.md` | The #2093/#2094 gate: measurement procedure, the frozen threshold + provenance, the hybrid-integrity guards, and the refuted gate constructions |
| `eval/` | `tasks.json` (committed golden task set, k=5), `run-eval.ts` runner, ranker seam (`hybrid \| bm25Only \| embeddingOnly \| random(seed) \| oracle \| nameSubstring \| descriptionSubstring`), baseline derivation (the export-opencode glob, computed offline; the pi arm reports `BASELINE_ARM=ABSENT` since #2093 removed `pi/tiers.yaml`), `results/` (gitignored per-run output) |
| `pi/` | pi binding (#2090) — default-exported extension factory: `search_skills` pull tool + `before_agent_start` push injection, `AskUserQuestion` tool, `skill-discovery.json` config |
| `opencode/` | OpenCode binding (#2091); one default export serves OpenCode 1 (`index.ts`) and OpenCode 2 (`v2.ts`, #4173), with the common half in `shared.ts`. The OpenCode 1 plugin: `search_skills` tool (pull), `experimental.chat.system.transform` push injection + defensive listing strip, `experimental.chat.messages.transform` ranking-input capture, `tool.execute.before` Claude Code variable rewrite (#2662), `[path, options]` tuple config |
| `tests/` | `bun test` suites: frontmatter diff vs `Bun.YAML`, BM25 goldens + committed `rank_bm25` fixture, indexer over the mini-marketplace fixture, cache, fusion, embeddings fallback matrix, eval meta-tests, the Claude-variable sweep over every foreign-visible skill (`claude-env.test.ts`) |

There is **no build step**: `tsconfig.json` is `noEmit` and both harnesses
consume `.ts` source directly (jiti / Bun). This also sidesteps the repo-wide
`dist/` gitignore trap — no compiled output exists to be silently swallowed.

## Dev commands

```
cd adapters && bun install        # once per checkout (or: just adapters-install)
bunx tsc --noEmit                 # type gate (bun runs TS but does not check)
bunx biome ci .                   # lint + format check
bun test                          # all suites incl. eval meta-tests
bun eval/run-eval.ts              # BM25-only smoke eval (no network)
bun eval/run-eval.ts --with-embeddings   # hybrid, needs ollama at localhost:11434
```

Justfile equivalents (repo root): `just adapters-test`, `just adapters-check`,
`just eval-adapter`, `just eval-adapter-hybrid`. CI runs the same commands in
`.github/workflows/test-adapters.yml`.

## Consumer wiring

**Step 1 for both harnesses is always:**

```
cd <checkout>/claude-plugins/adapters && bun install
```

This populates `adapters/node_modules`, which serves the OpenCode binding,
`eval/`, and `tests/`. The pi binding deliberately resolves nothing from it
at runtime (pi's extension loader aliases `typebox`, `@earendil-works/pi-tui` and pi types
to its own bundled copies); the install still matters for type-checking and tests.

### pi

**Try it with zero config changes** (nothing mutated — `-e` loads the extension
for one run):

```
just pi-adapter-check    # compare pi's setup with this checkout, no model call
just pi-adapter          # launch pi with the extension; add -p "…" for one-shot
```

`just pi-adapter` expands to `pi -e <checkout>/adapters/pi/index.ts`. The binding
derives `repoRoot` from its own location, so no config file is needed. Confirm
the replacement worked: with the extension the system prompt carries ~5 injected
skills instead of the ~95-skill native listing (measured 92→5 on pi 0.80.7).

**To make it permanent:**

```
just pi-adapter-register     # append to ~/.pi/agent/settings.json extensions[]
just pi-adapter-unregister   # reverse it
```

`pi-adapter-register` is idempotent and non-clobbering — it appends only the
one absolute path to the `extensions` array, preserves every other key, creates
the file if absent, and writes it mode `600`. Target a project scope instead
with `PI_SETTINGS=<project>/.pi/settings.json just pi-adapter-register` (but see
the Trust caveat below — global is preferred). Equivalent by hand:

```jsonc
// ~/.pi/agent/settings.json — prefer global over project scope (Trust caveat below)
{ "extensions": ["/abs/path/to/claude-plugins/adapters/pi/index.ts"] }
```

- **`extensions`, not `packages`.** pi loads a local extension file from the
  `extensions` array. That is a *different* mechanism from the `packages` array
  that `pi install` / `pi remove` / `pi list` manage (npm/git/local-path
  sources) — so `pi list` does **not** show the adapter, and that is expected,
  not a failure. `pi-adapter-register` edits `extensions` for exactly this
  reason; `pi install` would write the wrong key.
- `cd <checkout>/adapters && bun install` is required for `tsc` / `bun test`
  but **not** at pi runtime — pi's extension loader aliases `typebox` to its
  bundled copy and the pi types are `import type`-only. Skipping it surfaces as
  an explicit "run `bun install` in `<checkout>/adapters`" error, not a bare
  resolution stack.
- Any skills already sitting in `~/.pi/agent/skills/` are harmless — the
  binding strips `<available_skills>` and injects in its place, so the token
  saving lands whether or not that directory is populated. (The repo's tier
  installer that used to populate it was removed in #2093; leftovers from a
  pre-#2093 `just install-pi` run can be deleted at leisure.)

- Registers a `search_skills` tool (pull) and injects pins + ranked top-k
  into the system prompt per turn via `before_agent_start` (push), replacing
  the native `<available_skills>` listing in place (before the
  `Current working directory:` line). The binding never contributes paths
  via `resources_discover` — that would refeed the uncapped native listing
  it exists to replace.
- Makes Claude Code's skill variables work in pi's `bash` tool via a
  `tool_call` handler (shared helpers in `core/claude-env.ts`). A command
  referencing `${CLAUDE_SKILL_DIR}`, `${CLAUDE_PLUGIN_ROOT}` or
  `${CLAUDE_SESSION_ID}` gets one `export CLAUDE_SKILL_DIR=…
  CLAUDE_PLUGIN_ROOT=… CLAUDE_SESSION_ID=… PI_SESSION_FILE=…` line prepended,
  carrying only the variables it references (plus the session file). The
  skill directory is the first candidate under which every
  `${CLAUDE_SKILL_DIR}/<rel>` in the command exists, and under whose plugin
  directory (`<plugin>/skills/<name>` → `<plugin>`) every
  `${CLAUDE_PLUGIN_ROOT}/<rel>` exists, checked in order: SKILL.md files read
  this session, then `/skill:` expansions, then the index. If no candidate
  matches, or several indexed skills match different files, the call is
  blocked with a reason telling the model to substitute the SKILL.md's
  absolute directory.
  `CLAUDE_SESSION_ID` is derived from pi's UUIDv7 session id with the random
  bits first, so `claude-${CLAUDE_SESSION_ID:0:8}` differs between sessions.
  See [`docs/pi-export.md`](../docs/pi-export.md) § Claude Code variables in pi.
- **Trust caveat**: project-scope extensions load only **post-trust**; in
  `-p`/json/rpc modes with `defaultProjectTrust: ask` (the default) the
  extension is **silently skipped** — prefer global registration
  (`~/.pi/agent/settings.json`) or `--approve` for headless runs.
- Runs session-plugin's spinup and end nudges, which pi would otherwise never
  fire (`pi/session-nudges.ts`): the SessionStart hook script on
  `session_start`, and the Stop hook's gates reimplemented over pi's session
  entries on `agent_settled`. See [`docs/pi-export.md`](../docs/pi-export.md)
  § Session nudges.
- Registers `AskUserQuestion` (`pi/ask-user.ts`, #4006): Claude Code's question
  tool under the same name and input, so skills that gate on it work unchanged.
  See [`docs/pi-export.md`](../docs/pi-export.md) § Asking the user.
- Config: `~/.pi/agent/skill-discovery.json`, overridden key-by-key by
  project `.pi/skill-discovery.json` — except `repoRoot`, `endpoint` and
  `model`, which project scope may not set (see the scope note below). Missing
  file = all defaults (`repoRoot` derives from the extension's own location in
  this checkout):

```jsonc
// .pi/skill-discovery.json — all keys optional
{
  "repoRoot": "/abs/path/to/claude-plugins", // marketplace checkout to index
  "k": 5,                                    // push top-k (and search_skills default)
  "endpoint": "http://localhost:11434",      // embedding endpoint
  "model": "hf.co/CompendiumLabs/bge-small-en-v1.5-gguf:F16", // embedding model
  "pins": ["git-plugin:git-commit"],         // always injected (also accepts "project:<name>"); ranked results fill k after pins
  "plugins": ["git-plugin"],                 // filter marketplace plugins; absent/[] = every plugin (project-local skills always included)
  "push": true,                              // false = pull-only (debug/ablation)
  "sessionNudges": true                      // false = no session-plugin spinup/end nudges
}
```

  `just setup-pi <plugin>...` writes `plugins` into the global file
  (`PI_SKILL_DISCOVERY` overrides the path) and `just setup-pi` with no
  names removes it; `just pi-adapter-scope <config> <plugin>...` writes the
  same key into any one config file, which is how a repo gets its own scope
  (`just pi-adapter-scope .pi/skill-discovery.json git-plugin`). A `plugins`
  name the marketplace lacks warns and is
  ignored; a `plugins` value that is not an array of non-empty strings is
  ignored whole, with a warning that every plugin is indexed (both bindings). A filtered index merges into the embedding cache instead of
  pruning it, so the other plugins' vectors survive for the next unfiltered
  session.
  Unknown pins warn and are skipped; malformed config files are ignored
  with a warning (never fatal to the session). Warnings — including the
  BM25-only degradation notice when the embedding endpoint is unreachable —
  are emitted once per session on stderr, prefixed `skill-discovery:`.
  `just pi-adapter-status [dir] [query]` (`pi/status.ts`) prints exactly what
  the binding would resolve for a directory — the config files it read,
  `SKILL_SCOPE`, `PLUGINS`, `MODE`, `INDEXED`, `PROJECT_SKILLS` and optionally
  the ranked hits — in one process with no pi session and no model call, so a
  `plugins` filter is checkable offline. It mirrors `loadConfig` →
  `buildIndex`; `adapters/tests/pi-status.test.ts` pins that contract.
  **Project-scope keys**: the project file is parsed before pi's project trust
  decision (the Trust caveat above covers project-scope *extensions* only), so
  `repoRoot`, `endpoint` and `model` are **ignored at project scope**, with a
  once-per-session warning that names the ignored value. A cloned repo
  therefore cannot redirect what gets indexed or where query text is embedded
  before you approve it; set those three in the global file instead. `plugins`,
  `pins`, `k`, `push` and `sessionNudges` stay project-scopable — they choose
  *which* skills are indexed, not *where they come from*
  ([#3996](https://github.com/laurigates/claude-plugins/issues/3996)).
- Run consumers with no natively installed marketplace skills; `--no-skills`
  is optional (the binding never feeds the native loader).

### OpenCode

Step 1 (as above):

```
cd <checkout>/claude-plugins/adapters && bun install
```

The plugin file resolves `@opencode-ai/plugin` from `adapters/node_modules`
— OpenCode's background-install into config dirs does not cover a
checkout-resident plugin. A missing install surfaces as an explicit
"run `bun install` in `<checkout>/adapters`" error at plugin load. OpenCode 2
needs no install: its half of the binding imports nothing from OpenCode.

Step 2 — wire the plugin (path-like specs resolve relative to the declaring
config file; the tuple form carries the options):

```jsonc
// opencode.json
{
  "plugin": [["./../claude-plugins/adapters/opencode", { "k": 5, "pins": [] }]],
  "permission": { "skill": "deny" }
}
```

- `permission.skill = "deny"` is the primary native-listing suppression: it
  removes the `<available_skills>` block and the native `skill` tool in one
  stable config line. (`"tools": { "skill": false }` is a deprecated-surface
  alias — the top-level `tools` boolean map is normalized into root
  `permission` upstream.) Delivery is the model reading the path
  `search_skills` returns. The binding also defensively strips any
  remaining `<available_skills>` element in `system.transform` for
  consumers who forgot the config line.
- Options (all optional): `repoRoot` (default: this checkout, derived from
  the plugin file's location), `k` (push top-k, default 5), `endpoint` /
  `model` (embeddings; default `http://localhost:11434` /
  `hf.co/CompendiumLabs/bge-small-en-v1.5-gguf:F16`), `pins` (skill ids always injected first, including
  `project:<name>` local skills; unknown ids warn and skip), `plugins`
  (marketplace plugin names to index, e.g. `["git-plugin"]`; absent or empty
  indexes every plugin, while project-local skills are always included; a name
  the marketplace lacks warns and is ignored; a value with any element that is
  not a non-empty string is ignored whole, with a warning that every plugin is
  indexed, as in the pi binding; `just setup-opencode <plugin>...` writes it), `sessionNudges` (default `true`; `false` turns off
  session-plugin's spinup and end nudges). Invalid values warn and fall back
  to defaults.
- Runs session-plugin's spinup and end nudges (`opencode/session-nudges.ts`,
  #2802): the SessionStart hook script on `session.created`, its context
  pushed onto the system prompt until the session settles, and the Stop
  hook's gates over the session's messages on idle, with the offer sent by
  `session.promptAsync`. See
  [`docs/opencode-export.md`](../docs/opencode-export.md) § Session nudges.
- Push injection rides `experimental.chat.system.transform` (declared
  unconditionally — older OpenCode versions silently never call unknown
  hook names) and ranks against the latest user message captured via
  `experimental.chat.messages.transform`; the first turn injects pins only,
  and the ranked list can be one turn stale if the hooks race — the binding
  is pull-first by design. At init the binding logs the server version from
  `GET /global/health` (informational, never gating) to aid "why no
  injected block" debugging.
- Makes Claude Code's skill variables work in OpenCode's `bash` tool via a
  `tool.execute.before` hook, using the same resolver as pi (above). A
  `read` of a `SKILL.md` (`filePath`, relative paths resolved against the
  instance directory) records its directory, per session. The rewrite
  mutates `output.args.command` in place, because OpenCode passes that same
  object on to the tool. An unresolvable directory throws, which fails the
  call and hands the model the reason. Two differences from pi: there is no
  `/skill:` tier, and OpenCode keeps the rewritten command as the tool
  input, so the `export` line shows in the transcript. OpenCode's shell
  permission scan ignores it (`export` parses as a declaration, not a
  command). `CLAUDE_SESSION_ID` is hashed from OpenCode's `ses_…` id, whose
  prefix is time-ordered too. A `shell.env` hook sets `OPENCODE_SESSION_ID`
  (the raw id) on every `bash` call, which `distill-survey.sh` passes to
  `opencode export` to read the session (#2725).
  See [`docs/opencode-export.md`](../docs/opencode-export.md) § Claude Code
  variables in OpenCode.
- **OpenCode 2** gets the same behaviour from `opencode/v2.ts`. The hook names
  above are OpenCode 1's; there it is `ctx.tool.transform` for the tool (listed
  directly, not only in Code Mode), `ctx.tool.hook("execute.before")` for the
  rewrite and `ctx.session.hook("context")` for the push. That hook sees the
  messages and the system prompt together, so the ranking is never a turn stale.

## Project-local skills

Both bindings index project-local skills alongside marketplace skills so they
appear in per-turn push injection, `search_skills`, `pins`, and the
`${CLAUDE_SKILL_DIR}` fallback (`indexedDirs`):

- **Directories scanned** (in precedence order): `.claude/skills`,
  `.pi/skills`, `.agents/skills`, and `.opencode/skills`.
- **Ancestor walk**: starts at the active project directory (`ctx.cwd` in pi,
  `input.directory` in OpenCode) and walks upward up to and including the
  nearest `.git` root (directory or worktree file), closest directory first.
  Stops before `$HOME` when walking upward; if no `.git` is found, only the
  active directory itself is scanned.
- **IDs & precedence**: entries get `project:<skill-dir>` IDs (usable directly
  in `pins`, e.g. `"pins": ["project:my-skill"]`) and follow the same
  frontmatter and `compatibility: claude-code` rules as marketplace skills.
  Symlinked skill directories and symlinks to the same physical `SKILL.md`
  (such as `.agents/skills -> ../.claude/skills` or a symlink to a marketplace
  skill) are deduplicated by canonical realpath; on name collisions, the
  closest directory and earliest skill directory win.
- **Always included**: `plugins` filters marketplace plugins only — project-local
  skills are always indexed, and builds with project-local skills merge into the
  embedding cache rather than evicting other vectors.

## Embeddings (soft dependency)

Hybrid ranking needs a local [ollama](https://ollama.com) with
bge-small-en-v1.5 pulled:

```
ollama pull hf.co/CompendiumLabs/bge-small-en-v1.5-gguf:F16
```

It is the model `config-drift.py` uses, it embeds the corpus on a CPU within the
client's 30-second limit, and it takes no task prefixes
([#2529](https://github.com/laurigates/claude-plugins/issues/2529)). Ollama's own
library does not carry it; this is a third-party GGUF whose vectors matched
BAAI's ONNX weights (lowest cosine 0.9999986 over 59 descriptions). A config that
still sets `"model": "nomic-embed-text"` keeps working, with nomic's 768
dimensions and prefixes. Any other `model` must return 384 dimensions: one that
does not is ranked by keyword only, with a warning that names both widths.

When the
endpoint is unreachable, times out, or errors, the index degrades to
BM25-only for the session — search never hard-fails on the embedding side.
Embeddings are cached content-addressed under
`${XDG_CACHE_HOME:-~/.cache}/claude-plugins-adapters/embeddings/` (never
in-repo).

### Shared corpus index

`just corpus-index` embeds the checkout's rules, skills, agents and CLAUDE.md
files once, without ollama, for this package and for `config-drift.py`
([layout](../plugins/health-plugin/scripts/lib/corpus_index.py)). When that index
exists for the checkout and every indexed skill still has the recorded content
hash, its vectors are used and ollama embeds only the query and any
project-local skills. Otherwise the build warns `STALE` once, names the first
file that differs, and embeds the corpus itself as before. With no index at all
nothing changes. `just pi-adapter-status` prints which one was used as
`VECTORS=shared-index|ollama`.

The index's vectors come from the title, the description and the first 2,000
characters of `SKILL.md`, not from name and description. On 2026-12-31 both
retrieved an expected skill in the top 5 for 42 of the 59 positive tasks
(main 34 of 51 and headroom 8 of 8 with the index, 36 and 6 without).

## Eval harness

`bun eval/run-eval.ts` emits the structured contract (DESIGN §5.3):

```
=== EVAL === MODE=hybrid|bm25-only K= TASKS= DEGRADED_QUERIES=
=== EMBEDDING === MODEL= DIGEST= DIMENSIONS= PREFIX_SCHEME= VECTORS=ollama|shared-index   (NA in a bm25-only run)
=== RETRIEVAL_MAIN === HIT_AT_1= HIT_AT_K= MRR= TASKS=
=== RETRIEVAL_HEADROOM === HIT_AT_1= HIT_AT_K= MRR= TASKS=
=== NEGATIVES === TOP1_MARGIN_NEG_P50= ... (report-only)
=== TOKENS === BASELINE_PI_TOKENS= BASELINE_OC_TOKENS_ESTIMATED= ADAPTER_TOKENS= BASELINE_ARM=PRESENT|ABSENT
=== CUTOVER === STATUS=UNFROZEN|PASS|FAIL|NA_BM25   (informational; see CUTOVER.md)
=== GATE === STATUS=PASS|FAIL                       (machinery only — the CI assertion)
```

The two strata are pinned to the task set's own `stratum:` tags, never derived
from `pi/tiers.yaml` — `RETRIEVAL_MAIN` is paraphrase + ambiguity + terse (52
tasks), `RETRIEVAL_HEADROOM` is `stratum:excluded` (8). `MAIN` means exactly
*retrieval quality on the main positives* and asserts nothing about any
baseline. The threshold is hybrid-scoped, so the BM25-only CI run reports
`CUTOVER STATUS=NA_BM25` rather than a bogus `FAIL`.

Retrieval/token metrics are informational in CI; the correctness teeth are
the meta-tests in `tests/eval-meta.test.ts` (random-fails-every-seed /
oracle-passes, substring-ranker separation, per-skill token calibration
111±20%, trigram leakage lint, schema checks, hybrid-integrity guards).
The #2093/#2094 cutover threshold is frozen only by the local procedure in
[`CUTOVER.md`](CUTOVER.md), never by CI. `BASELINE_OC_TOKENS_ESTIMATED` is a
chars/4 proxy over the pi entry template; it was calibrated against OpenCode's
own listing on 2026-08-24 and reads **+1.4%** high (90.5 proxy vs 89.3
measured, inside the ±20% band) — see [`CUTOVER.md`](CUTOVER.md) §8.

### Comparing embedding models

Four flags select the embedding side of a `--with-embeddings` run. Passing
one without `--with-embeddings`, an unknown flag, or an invalid value exits 2
before anything runs.

| Flag | Default | Notes |
|---|---|---|
| `--embed-model <name>` | `hf.co/CompendiumLabs/bge-small-en-v1.5-gguf:F16` | Any model in the local ollama |
| `--embed-dimensions <n>` | `384`, or `768` for `nomic-embed-text` | Must equal the model's output width, or the index degrades to BM25 and the gate fails |
| `--prefix-scheme nomic\|none` | `none`, or `nomic` for `nomic-embed-text` | `nomic` sends `search_document: ` / `search_query: `; `none` sends raw text, for prefix-free models such as bge-small-en-v1.5 |
| `--corpus-index` | off | Read the corpus vectors from the shared index; the gate fails when it is absent or stale. The frozen threshold is for runs without it |

```
cd adapters && bun eval/run-eval.ts --with-embeddings --embed-model nomic-embed-text
```

Every results file records what produced its vectors in a `provenance` block
with the keys the frozen threshold in `tasks.json` carries: `embedding_model`,
`embedding_model_digest` (read from ollama's `/api/tags`),
`embedding_dimensions`, and `prefix_scheme` (`"/"` for `none`). All four are
`null` in a bm25-only run, and a hybrid run that cannot resolve one is a
`GATE FAIL`. The prefix scheme is part of the embedding cache key, so
switching it re-embeds the corpus.

## Freezing the cutover threshold

Full procedure, guards, and the refuted constructions:
[`CUTOVER.md`](CUTOVER.md). Frozen 2026-12-31 at `main_hit_at_k_min = 0.60`
(measured 0.7059 hybrid). The measurement:

```
ollama pull hf.co/CompendiumLabs/bge-small-en-v1.5-gguf:F16
mv "${XDG_CACHE_HOME:-$HOME/.cache}/claude-plugins-adapters/embeddings" /tmp/emb-bak
cd adapters && bun eval/run-eval.ts --with-embeddings
```

A run is admissible only if the *same* run reports `MODE=hybrid`,
`DEGRADED_QUERIES=0`, and `GATE STATUS=PASS`. Three guards make a fake hybrid
run a `GATE FAIL` instead of a silent pass: the mode check (both directions),
the per-query degradation counter (`core/search.ts` swallows those failures
for the shipping path, so `mode` alone is not sufficient), and a score-shape
check (RRF caps at 0.0333; raw BM25 tops ~1–10).

To regenerate the BM25 reference fixture (only when deliberately taking a
fresh corpus snapshot): `uv run tests/gen-bm25-reference.py`.

## What this package is not

- Not a marketplace plugin (no `-plugin` suffix, no marketplace entry, no
  release-please package — `feat(adapters)` commits bump nothing).
- Not published to npm (`"private": true`); harnesses load the `.ts` source
  from this checkout.
- Not a replacement for the OpenCode **agent and hook** export — OpenCode does
  not auto-load `~/.claude/agents/` and has no hook surface, so
  `just export-opencode` still projects both. It *is* the replacement for the
  skill half: the rulesync export was retired in #2094 once the OpenCode token
  calibration landed ([`CUTOVER.md`](CUTOVER.md) §8), as the pi tier installer
  was in #2093.
