# pi (pi.dev) skill discovery & local-model orchestration

Run this marketplace's skills inside **pi** ([pi.dev](https://pi.dev),
`@earendil-works/pi-coding-agent`) against a **local model** (mlx_lm.server /
ollama). The sibling of [`opencode-export.md`](opencode-export.md) — same goal
(local-model testing of our skills), a much thinner pipeline.

> **Why the `-export.md` suffix, when pi exports nothing here?** The name mirrors
> the OpenCode sibling so the pair stays findable together — but for **skills**
> pi has no static export step at all. It reads `SKILL.md` in place through the
> runtime adapter ([`../adapters/pi/`](../adapters/pi/), ADR-0022), and nothing
> is copied into `~/.pi/agent/skills/`. So this file is the pi **adapter** doc
> that happens to carry the sibling's name. (OpenCode's export is real: it
> projects **subagents and hooks**, because OpenCode reads neither
> `.claude/agents/` nor `hooks.json` — skills reach it through the same adapter.)

> **The tier installer is gone (#2093).** Skill discovery is now the
> **ADR-0022 adapter**'s job: `pi/tiers.yaml`, `scripts/install-pi.sh`,
> `scripts/check-pi-tiers.sh` and the `install-pi` / `install-pi-domain` /
> `pi-tiers` / `check-pi-tiers` recipes were removed after the adapter's
> retrieval eval gate was measured and frozen on 2026-07-22
> ([`../adapters/CUTOVER.md`](../adapters/CUTOVER.md)). Nothing needs to be
> copied into `~/.pi/agent/skills/` any more.

## Why pi needs almost no pipeline

pi loads Claude Code `SKILL.md` files **unmodified**. Validated on pi 0.80.6:
pi is *strictly more lenient* than the retired rulesync converter was — it
accepts display-name `name:` values (`UnoCSS`), unprefixed names
(`ground-response`), comma-string `allowed-tools`, and extra frontmatter, all of
which that converter's normalization layer had to rewrite. **None of it was ever
needed for pi**, and since #2094 none of it runs for OpenCode either — both
harnesses now read `SKILL.md` in place through the adapter. pi also reads
`CLAUDE.md` natively and does the same progressive disclosure as Claude Code
(only `name`+`description` surfaced up front; the body loads on demand via
`read` / `/skill:name`).

So the only thing worth building was a way to keep the *listing* affordable.

## The one real gap: pi doesn't budget the skill listing

Claude Code caps the up-front skill-description listing at
`skillListingBudgetFraction × context`. **pi has no such budget** — every
skill it discovers costs ~111 tokens of standing per-turn context (measured, pi
0.80.6), dead linear and uncapped:

| Skills in the listing | Standing cost/turn | On a 128K local context |
|------------------|--------------------|-------------------------|
| ~20 | ~2.2K | negligible |
| 94 | ~10.4K | ~8% — fine |
| ~200 | ~22K | tight |
| all ~400 | ~45K | fatal (401 skills hangs the turn >2min; ≤200 fine) |

On a 1M-context Claude at `skillListingBudgetFraction 0.1` this is invisible; on
a small local quant it wedges the agent.

Two answers were built for this. The **tier installer** (retired) curated a
~95-skill subset into pi's native scopes and paid ~9,900 standing tokens for it,
at the cost of a hand-maintained manifest that restated facts already in the
marketplace. The **adapter** (current) replaces the native listing outright.

## The adapter (ADR-0022)

`adapters/pi/` is a pi extension that strips the native `<available_skills>`
block and injects, in its place, a small set of pins plus a per-turn **ranked
top-k** slice — while exposing a `search_skills` **pull tool** for everything
else. All ~400 skills stay reachable at **~600 standing tokens/turn** instead of
the tier's ~9,900, and there is no curation manifest to drift.

Full documentation — configuration keys, the Trust caveat, the ranker, and the
eval harness — is [`../adapters/README.md`](../adapters/README.md) § pi. Read it
there rather than restating it here.

```
just harness-sync pi         # fix whatever is missing or outdated, and report it
just pi-adapter-check        # the same checks without changing anything (§ Extension surfaces)
just pi-adapter-status       # what it resolves for THIS directory: scope, mode, counts, top hits
just pi-adapter              # trial it, ZERO config changes (pi -e <path>)
just pi-adapter-register     # persist into ~/.pi/agent/settings.json extensions[]
just pi-adapter-unregister   # reverse the above
```

`just pi-adapter-register` is idempotent and non-clobbering. Note pi loads local
extensions from `extensions`, **not** the `packages` array `pi install` / `pi
list` manage — so `pi list` will not show it; that is expected, not a failure.

## Claude Code variables in pi

Claude Code substitutes `${CLAUDE_SKILL_DIR}` and `${CLAUDE_SESSION_ID}` into a
skill's text before the model sees it, and sets `${CLAUDE_PLUGIN_ROOT}` to the
skill's plugin directory. pi does none of this: it performs no variable
substitution, and its `bash` tool exports no such variables. Without the adapter,
a command such as `task-add`'s `bash "${CLAUDE_SKILL_DIR}/../../scripts/ensure-udas.sh" --check`
runs as `bash "/../../scripts/ensure-udas.sh" --check`. Around 60 skills that pi
loads are affected. The OpenCode binding shares the same resolver
(`adapters/core/claude-env.ts`).

The adapter's `tool_call` handler rewrites the `bash` input before it runs.
Skill text is untouched, so Claude Code's behaviour does not change.

| Step | Behaviour |
|---|---|
| Record | A `read` of a `*/SKILL.md` records that directory; a `/skill:` expansion (`<skill … location="…">` in the prompt) records its directory too |
| Resolve | Every `${CLAUDE_SKILL_DIR}/<rel>` (or `$CLAUDE_SKILL_DIR/<rel>`) in the command must exist under the chosen directory, and every `${CLAUDE_PLUGIN_ROOT}/<rel>` under its plugin directory (`<plugin>/skills/<name>` → `<plugin>`). Read history is tried first (most recent first), then `/skill:` expansions, then every indexed skill |
| Rewrite | One line, `export CLAUDE_SKILL_DIR='…' CLAUDE_PLUGIN_ROOT='…' CLAUDE_SESSION_ID='…' PI_SESSION_FILE='…'`, is prepended, single-quote-escaped, carrying only the variables the command references. Heredocs, `set -e`, and a leading `cd` behave as before. Commands that reference none of the variables pass through unchanged |
| Block | No candidate matches, or several indexed skills match different real files (two skills each shipping `scripts/run.sh`): the call is blocked and the reason tells the model to replace `${CLAUDE_SKILL_DIR}` with the absolute directory of the SKILL.md it is following (and `${CLAUDE_PLUGIN_ROOT}` with that skill's plugin directory) |

pi clones tool arguments before `tool_call` runs, so the prepended line reaches
execution but not the transcript or the model's context.

`CLAUDE_SESSION_ID` is never pi's raw session id. pi mints UUIDv7 ids whose
first eight hex characters are timestamp bits, and four skills
(`task-claim`, `task-status`, `task-release`, `git-coworker-check`) build an
agent identity as `claude-${CLAUDE_SESSION_ID:0:8}`. Two sessions started within
about a minute would share it. The adapter exports a permutation of the pi id
with the random bits first. A command that references only `CLAUDE_SESSION_ID`
is never blocked. `PI_SESSION_FILE` carries pi's session transcript path for
scripts that need it.

A bare `task start` gets no agent identity under pi. taskwarrior-plugin's native
on-modify hook (`install-native-hooks`) stamps `agent` from `CLAUDE_SESSION_ID`
in its own environment whatever the command says, and the adapter exports the
variable only into a `bash` call whose text references it. `task-claim` names
the variable in its command, so its claims carry an agent; the hook still stamps
`host`, `branch` and `worktree` on a bare `task start`.

## Session nudges

session-plugin's two nudges are Claude Code hook-manifest entries, which pi never
reads. The adapter runs both itself (`adapters/pi/session-nudges.ts`, #2661),
with the gates, offer text and spinup hook run in `adapters/core/session-nudges.ts`,
which the OpenCode binding shares (#2802):

| Nudge | pi event | Behaviour |
|---|---|---|
| Spinup | `session_start` | Runs `plugins/session-plugin/hooks/session-spinup-nudge.sh` unchanged with Claude Code's SessionStart stdin. pi's `startup` and `resume` pass through as the hook's `source`; `/fork` counts as a resume and `/new` as Claude Code's `/clear`, which the hook ignores. The hook's `additionalContext` is queued with `pi.sendMessage(..., { deliverAs: "nextTurn" })` |
| End | `agent_settled` | The Stop hook's gates, reimplemented over pi's session entries: six user turns not counting `/skill:` expansions, a wind-down phrase in the latest genuine user message, no `session-wrap`/`session-end`/`session-distill` already loaded (by `/skill:` or by a `read` of its `SKILL.md`), and taskwarrior on `PATH` or a `.claude/rules/` or justfile to capture into. pi has no Stop `block`, so the offer is a follow-up message that triggers one more turn |

Each fires at most once per session. The spinup hook keeps its own state file;
the end offer is persisted in the session as a custom message, so a resumed
session is not offered twice. `"sessionNudges": false` in `skill-discovery.json`
turns both off. The end nudge's phrase list, turn threshold, window and offer
text are copies of the shell hook's, and `adapters/tests/pi-session-nudges.test.ts`
reads the hook and fails when they diverge.

## Asking the user

pi has no question tool of its own. The adapter registers one under Claude
Code's name, `AskUserQuestion`, with the same input (`adapters/pi/ask-user.ts`,
#4006), so a skill that gates on it needs no rewording and the turn stays open
while the user decides. Without the adapter, a skill follows its fallback
sentence: plain text, then the end of the turn (the convention is
`.claude/rules/skill-execution-structure.md` § Confirmation Gates).

| Case | Behaviour |
|---|---|
| Several questions | Asked one after another, numbered |
| Single choice | pi's own selector |
| `multiSelect` | A checklist in the TUI. RPC mode cannot show a custom component, so there the selector reopens after each toggle until `Done` |
| A long checklist | Shows the options around the cursor and an `(n/total)` counter; the key hint stands above the list |
| Another answer | Every question ends with `Other (type an answer)`. An empty or cancelled text field returns to the options, with the ticks kept |
| Escape | The remaining questions are dropped, and the result says the user did not answer, with any earlier answers |
| No UI (`-p`, json) | Returns `{ "status": "no-ui", "questions": [...] }` at once and tells the model to ask in its reply |
| Two calls in one message | Queued, one dialog at a time. Other tools in the message keep running |

`agent_settled` fires only after the answer and the rest of the turn, so the
end nudge (§ Session nudges) does not race an open question. Checked on pi
1.11.0 with a scripted model (2026-12-24).

## Extension surfaces

pi ships without subagents and without an MCP client by design, so running the
marketplace's skills, agents, `.mcp.json` servers and safety hooks under pi
takes four extensions:

| Surface | Extension | Install | Documented in |
|---|---|---|---|
| Skills | `adapters/pi/` (ADR-0022) | `just pi-adapter-register` | § The adapter |
| Subagents | `@tintinweb/pi-subagents` | `pi install npm:@tintinweb/pi-subagents` | § Subagents |
| MCP servers | `pi-mcp-adapter` | `pi install npm:pi-mcp-adapter` | § MCP servers, below |
| Safety hooks | `dist/pi/extensions/plugin-hooks/` | `just install-pi-hooks` | § Safety hooks |

`just pi-adapter-check` reports each of them, and `just harness-sync pi` installs
or updates what is missing or outdated ([`harness-sync.md`](harness-sync.md)).
Packages are looked up in the `packages` array of `~/.pi/agent/settings.json` (or
`$PI_CODING_AGENT_DIR/settings.json`), where an npm, git or local-path source
counts, and in the `npm/node_modules/` tree that `pi install` fills. The adapter
is not a package: it is registered through `extensions`.

### MCP servers (`pi-mcp-adapter`)

pi-mcp-adapter reads the same project `.mcp.json` that Claude Code does, plus
the user-global `~/.config/mcp/mcp.json`. Servers configured for this
repository, or written by `configure-plugin:configure-mcp`, connect without
changes, including `${VAR}` references in `env`. It does not register each
server's tools. The model gets one `mcp` proxy tool for searching, describing
and calling them (`mcp({ search: "…" })`, then `mcp({ tool: "…", args: {…} })`),
and by default a server connects only when one of its tools is first called.

It differs from Claude Code in four places:

- **Claude Code's own user-scoped servers are not loaded.** Host-specific
  configs are adopted explicitly with `/mcp setup` (or `pi-mcp-adapter init`),
  or loaded as a fallback when `settings.hostConfigDiscovery` is `"on"`.
- **`/mcp disable <server>` persists** in the project's `.pi/mcp.json`. In Claude
  Code it lasts one session.
- **No approval step** is documented for a project `.mcp.json` server; the
  adapter uses the file immediately. Per-call approval is opt-in through
  `settings.approveTools`.
- **Plugin hooks do not run.** Its `claudePlugins` setting loads a Claude
  plugin's `.mcp.json` and skills but never executes the plugin's hooks (#2634
  covers hooks). No marketplace plugin ships a `.mcp.json` today.

A subagent reaches the proxy through the extension's name, which pi-subagents
takes from the package directory: `pi-mcp-adapter`, not the `mcp` used in
pi-subagents' README examples. An exported agent needs no selector for it, for
the reason under [Web tools](#web-tools-webfetch-websearch). An agent you write
yourself with an `ext:` entry must name every extension it should keep:
`tools: "*, ext:pi-mcp-adapter/mcp, ext:claude-plugins-adapters"`.

## Pipeline

```
adapters/pi/index.ts ──▶ ~/.pi/agent/settings.json extensions[]  (just pi-adapter-register)
                         (search_skills pull + ranked top-k push, ~600 tok/turn)

.claude/agents/*.md   ──▶ dist/pi/agents ──▶ ~/.pi/agent/agents/    (just export-pi-agents)
                         (21 subagents; pi does not read .claude/agents/)

mlx_lm.server ──▶ models.json ──▶ pi --model mlx-local/<id>
```

### 1. Wire up skill discovery

```
just pi-adapter-check            # what is set up, missing or outdated
just pi-adapter-register         # persistent; or `just pi-adapter` to trial it
```

### 2. Serve the model

```
uv tool install mlx-lm
just serve-pi-model              # mlx_lm.server --model <pi_model> --port 8080
curl -s localhost:8080/v1/models # verify it is up
```

`pi_model` / `pi_port` are overridable (`just pi_model=… serve-pi-model`, or
`PI_MODEL` / `PI_PORT`).

### 3. Point pi at the local endpoint — `~/.pi/agent/models.json`

pi reads custom OpenAI-compatible providers from `~/.pi/agent/models.json`
(re-read on every in-session `/model` switch — no restart needed). For an
mlx_lm.server / ollama endpoint:

```json
{
  "providers": {
    "mlx-local": {
      "baseUrl": "http://localhost:8080/v1",
      "api": "openai-completions",
      "apiKey": "mlx",
      "compat": {
        "supportsDeveloperRole": false,
        "supportsReasoningEffort": false
      },
      "models": [
        {
          "id": "mlx-community/Qwen3.6-35B-A3B-4bit",
          "name": "Qwen3.6 35B A3B 4bit (local)",
          "contextWindow": 128000,
          "maxTokens": 32000,
          "cost": { "input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0 }
        }
      ]
    }
  }
}
```

The `compat` flags matter for local servers: many OpenAI-compatible servers
don't understand the `developer` role reasoning-capable models use
(`supportsDeveloperRole: false` sends the system prompt as a plain system
message), nor `reasoning_effort` (`supportsReasoningEffort: false`).

`just setup-pi` records the plugin scope, runs `just harness-sync pi`
([`harness-sync.md`](harness-sync.md)) to register the adapter and install the
subagents (§ Subagents) and safety hooks (§ Safety hooks), then prints this block
(with your `pi_model` / `pi_port` interpolated) plus the run command.

#### Limiting setup to named plugins

`just setup-pi git-plugin macos-plugin` limits all three surfaces to those
plugins:

| Surface | What changes |
|---|---|
| Skills | `"plugins": ["git-plugin", "macos-plugin"]` in `skill-discovery.json` (global `~/.pi/agent/skill-discovery.json`, or `PI_SKILL_DISCOVERY`); the adapter indexes only those plugins' skills |
| Subagents | Only their agents are installed; zero is fine |
| Safety hooks | Only the hooks they own; when they own none, an earlier `plugin-hooks` install is removed |

`scripts/set-adapter-plugins.sh` writes the key with jq, keeping every other
key. `just setup-pi` with no names removes `plugins`, so an unscoped re-run
indexes every plugin again. A name that is not a plugin directory exits 2 before
anything is written. Agents that sync installed for a wider scope are removed;
your own stay. A filtered index
merges its embeddings into the shared cache instead of pruning it, so the next
unfiltered session does not re-embed the other plugins.

Which plugins? [`PLUGIN-MAP.md`](PLUGIN-MAP.md) groups them by tier and domain;
a repo-scoped set is usually 15–20 of them (this repo's examples: a
reverse-engineering repo takes `reverse-engineering-plugin` + the host-language
planners, not the k8s/terraform/frontend ones).

#### Project scope

`setup-pi` scopes the **global** config, which is the right default for a
machine. For one repo, write its own config instead — the adapter reads the
global file and then overrides it key by key from `<project>/.pi/skill-discovery.json`:

```
just pi-adapter-scope .pi/skill-discovery.json git-plugin macos-plugin  # set
just pi-adapter-scope .pi/skill-discovery.json                          # delete the key (back to every plugin)
PI_SKILL_DISCOVERY=.pi/skill-discovery.json just setup-pi git-plugin    # the same file, via setup-pi
```

`pi-adapter-scope` touches only the `plugins` key of the file you name, so it is
safe against a config that already pins or customises other keys. The equivalent
OpenCode knob is `OPENCODE_CONFIG=.opencode just setup-opencode` (§ project scope
in [`opencode-export.md`](opencode-export.md)); pi's is the config path itself,
which is why the recipe takes it as an argument.

Any key can be set from the project file, not only `plugins` — **except**
`repoRoot`, `endpoint` and `model`. Those three decide what is indexed and where
the user's query text is embedded, and the adapter parses this file itself,
before pi's project trust decision (pi resolves trust before loading `.pi`
config, but not for a file it never learned about). Ignoring them closes the
channel: a cloned repository cannot point the index at another checkout or the
embedder at another endpoint before you approve anything.

They are not silently dropped. A project file that sets one of them is ignored
**with a warning**, emitted once per session on stderr, naming the ignored value
and where it belongs instead — `~/.pi/agent/skill-discovery.json`, or the file
`PI_SKILL_DISCOVERY` names. Everything else stays project-scopable: `plugins`,
`pins`, `k`, `push` and `sessionNudges` choose *which* skills are indexed, not
*where they come from* ([#3996](https://github.com/laurigates/claude-plugins/issues/3996)).

Verify the result rather than the file:

```
just pi-adapter-status                      # this directory (wherever just was invoked)
just pi-adapter-status . 'deploy the SD card'
```

It runs the binding's own `loadConfig` → `buildIndex` in one process — no pi
session, no model call — and prints `KEY=value` lines: `CONFIG_GLOBAL`/
`CONFIG_PROJECT` (which files were read), `SKILL_SCOPE`, `PLUGINS`, `MODE`
(`hybrid`, or `bm25-only` when the embedder is unreachable), `INDEXED`,
`MARKETPLACE`, `PROJECT_SKILLS` and the ranked `HIT[n]=` list for an optional
query. Config and scan warnings go to stderr with the `skill-discovery:` prefix
a live session uses, so a typo'd key shows up here too. A BM25-only index is
reported, not failed: the exit status stays 0 for everything the adapter itself
tolerates.

### 4. Run pi against the local model

```
cd <project>
pi --model mlx-local/mlx-community/Qwen3.6-35B-A3B-4bit
```

The end-to-end question this answers: does a **small local model actually
invoke** a skill (not merely list it)? That is the real fidelity test — listing
is cheap; a weak quant choosing and reading the right `SKILL.md` on intent is
what makes this useful for local-model testing. The adapter's retrieval quality
on exactly that question is what the eval harness measures
([`../adapters/README.md`](../adapters/README.md) § eval).

## Subagents (`just export-pi-agents`)

Subagents are the one surface pi **cannot** read in place: it never looks at
`.claude/agents/`, so all 21 marketplace agents stay invisible until they are
projected into pi-subagents' frontmatter (#2633). `just setup-pi` does this;
the recipes are standalone too:

```
just export-pi-agents              # -> dist/pi/agents/*.md (source read-only, output reproducible)
just install-pi-agents             # -> ~/.pi/agent/agents/   (additive, global scope)
just install-pi-agents .pi/agents  # -> project scope, which overrides global
just install-pi-agents ~/.pi/agent/agents inherit   # local-model-only pi: drop the model pin
just install-pi-agents ~/.pi/agent/agents preserve "" git-plugin   # only git-plugin's agents
```

`install-pi-agents` self-skips with a hint when `@tintinweb/pi-subagents` is not
installed — pi ignores `.pi/agents/` entirely without it, so installing anyway
would look like it worked and change nothing. Re-running is safe: the copy is
additive (your own agent files are never removed, and one with the name of ours
is left alone and named) and it takes its input from a fresh export in a temp dir.

### What survives, and the two edges that do not

pi's agent schema is close to Claude Code's, so most of the projection is a
rename (`maxTurns` → `max_turns`) rather than a loss:

| Claude Code | pi | Note |
|---|---|---|
| `Read`, `Write`, `Edit` | `read`, `write`, `edit` | |
| `Glob` | `find` | pi's file-pattern search |
| `Grep` | `grep` | |
| `Bash(cmd *)` | `bash` | **scope dropped** — see below |
| `Agent(a, b)` | `allowed_subagents: a, b` | nesting; default-off and separate from `tools:` |
| `Agent` | `allowed_subagents: all` | a bare grant allows every agent type |
| `skills: [a, b]` | `skills: a, b` | both preload; pi's list form also drops the inherited rest |
| `model` | `model`, per `--model` and `--model-map` | `preserve` (default) emits the source `model: opus`; `inherit` emits no `model:` key; any other value replaces the pin on every agent; `--model-map` sends each pinned tier to its own target — see [The model pin](#the-model-pin) |
| `color`, `thinking`, `maxTurns` | same, `max_turns` | |
| `TodoWrite`, `TaskOutput` | *dropped* | no pi built-in exists |
| `WebFetch`, `WebSearch` | *dropped* | no pi built-in exists; the tools come from an extension, see [Web tools](#web-tools-webfetch-websearch) |
| `context: fork` | *dropped* | a skill field that Claude Code ignores on an agent (#2646), removed from every marketplace agent (#2722); an agent that regains it is reported under `DROPPED_KEYS=`, because `inherit_context:` would hand the pi agent the parent conversation, which the source agent never had |

The exporter reports rather than silently adjusts. On the corpus today it prints
`WIDENED_BASH=158` (every scoped `Bash(git diff *)` grant becomes an unscoped
`bash`, because pi's `tools:` is a name-only allowlist — that is a **privilege
widening**, and a property of the target schema, not something this repo can
narrow), `MODEL_MODE=preserve` with `MODEL_PINS=22` (the count of emitted
pins), `AGENTS_WITH_NESTING=1`, and `DROPPED_TOOLS=` / `DROPPED_KEYS=` naming
each loss per agent.

#### Read-only agents that gain a shell (`READONLY_WIDENED=`)

The widening matters most for agents that are read-only by construction: they
grant no `Write` and no `Edit`, so a scoped `Bash` is their only mutation path,
and after projection that path is an unrestricted `bash`. The exporter names
them in `READONLY_WIDENED=` (#2645). They are exported anyway, as an accepted
widening: pi's `tools:` takes tool names only, so a scoped grant cannot be
narrowed, and dropping `bash` would stop each agent doing its job. The six
today:

<!-- readonly-widened:start -->
| Agent | Scoped `Bash(...)` grants | What the shell is for |
|---|---|---|
| `plugins/testing-plugin/agents/test-runner.md` | 15 | test runners (`npm test`, `pytest`, `cargo test`, `go test`, `just`, …) |
| `plugins/agents-plugin/agents/dependency-audit.md` | 19 | `npm audit`, `pip-audit`, `cargo audit`, `snyk`, package listings |
| `plugins/agents-plugin/agents/performance.md` | 12 | `hyperfine`, `py-spy`, `perf`, benchmark runs, `git diff` |
| `plugins/agents-plugin/agents/security-audit.md` | 9 | `semgrep`, `bandit`, `trufflehog`, `gitleaks`, `git log`/`diff` |
| `plugins/agents-plugin/agents/review.md` | 8 | `git diff`/`log`/`show`, `gh pr`, test runs |
| `plugins/kubernetes-plugin/agents/k8s-diagnostics.md` | 5 | `kubectl`, `helm`, `kustomize`, `git diff` |
<!-- readonly-widened:end -->

`scripts/tests/test-export-pi-agents.sh` (case L) runs the exporter on the
corpus and fails when `READONLY_WIDENED=` differs from this table, so an agent
that adds a scoped `Bash` without `Write`/`Edit` must be listed here before it
ships. A command-scoped `tools:` entry upstream in pi-subagents is the only fix
that keeps both the posture and the capability; until then, prefer running
these agents on trusted input in pi.

#### Web tools (`WebFetch`, `WebSearch`)

Install [`@ollama/pi-web-search`](https://www.npmjs.com/package/@ollama/pi-web-search)
(it needs a running ollama) and every exported agent, `research` included, can
call `web_search` and `web_fetch`:

```
pi install npm:@ollama/pi-web-search
```

The exporter adds nothing for this. In pi-subagents the plain names in `tools:`
limit the built-ins only, and an agent without an `ext:` entry gets the tools of
every loaded extension. One `ext:` entry turns that into an allowlist, so
`tools: find, read, ext:pi-web-search/web_search` would take `search_skills`
away. The tools each agent was offered, recorded from pi 1.12.0 with
pi-subagents 0.27.0, pi-web-search 0.0.5 and this adapter (#2647):

| `tools:` | Extension tools offered |
|---|---|
| `find, read` (what the exporter emits) | `search_skills`, `AskUserQuestion`, `web_search`, `web_fetch` |
| `find, read, ext:pi-web-search/web_search` | `web_search` |
| `find, read, ext:claude-plugins-adapters, ext:pi-web-search/web_search, ext:pi-web-search/web_fetch` | `search_skills`, `AskUserQuestion`, `web_search`, `web_fetch` |

The ranked skills were in the agent's system prompt in all three, because an
extension's handlers run even when its tools are hidden. The adapter answers to
two selector names: `claude-plugins-adapters`, from `adapters/package.json`, and
`pi`, from its directory. Use the first. A selector for an extension that is not
installed grants nothing and leaves the others working.

### The model pin

Every marketplace agent pins `model: opus`. That is a Claude Code decision
(`.claude/rules/agent-development.md` § Model Selection), and pi honours it only
when a configured provider resolves the alias. On a **local-model-only** pi —
the mlx_lm.server / ollama setup this page is about — nothing resolves it, so pi
marks every dispatch `(unavailable, fallback: inherit)` and runs the agent on
the parent's model anyway. The pin is inert there, and the fallback notice is
noise on exactly the runs where the question is how the local model behaves
(#2649).

The exporter's `--model` flag (the `model` parameter of both recipes) picks the
behaviour:

| `--model` | Emitted | Use when |
|---|---|---|
| `preserve` (default) | the source `model:` verbatim | pi has a provider that resolves `opus` |
| `inherit` | no `model:` key at all — pi's spelling of "run on the session model"; an empty `model:` would be a null value, which pi reads differently | a local-model-only pi |
| `<model>` | `model: <model>` on every agent, pinned or not | every agent should run on one named pi model (`sonnet`, `mlx-local/<id>`) |

```
just export-pi-agents dist/pi inherit
python3 scripts/export-pi-agents.py --model=inherit . dist/pi
```

The report prints `MODEL_MODE=` and counts emitted pins in `MODEL_PINS=`, so
`inherit` reads `MODEL_PINS=0`. An empty value or one with whitespace exits 2
before anything is written. The default stays `preserve` so nobody loses the
pin without asking; whether a small local quant does better or worse than the
parent's model on these agents is unmeasured.

`--model-map` (the `model_map` recipe parameter) translates by tier instead of
replacing every pin. An agent whose source pin names a mapped tier gets that
tier's target, a pi model id or `inherit`. Every other agent, unpinned ones
included, follows `--model`. This keeps the cost split the source pins encode,
for example opus agents on a larger model and haiku agents on a cheaper one:

```
just install-pi-agents ~/.pi/agent/agents preserve 'opus=opencode-go/glm-5.3,haiku=opencode-go/glm-5.3-flash'
python3 scripts/export-pi-agents.py --model-map opus=prov/large,haiku=prov/small . dist/pi
```

The report adds `MODEL_MAP=` and `MODEL_MAP_UNUSED=`, which lists tiers no
exported agent pins (a typo, or a tier the corpus does not use yet). A missing
`=`, an empty tier or target, a tier mapped twice, or a `preserve` target exits 2
before anything is written.

A pinned `model:` also outranks the `model` parameter of pi-subagents' `Agent`
tool (its `invocation-config.ts`: `agentConfig?.model ?? params.model`). So an
exported pin keeps subagents off an expensive session model, and a per-call
override only takes effect on an agent exported without a pin.

### Verifying it landed

`/agents` in a pi session lists every agent type it loaded, project and global.
`scripts/tests/test-export-pi-agents.sh` is the offline half: it executes the
exporter against a fixture and pins the mapping, the widening/drop reports, the
skip-on-missing-description path, and the emitted tool names against pi's seven
built-ins (an unknown `tools:` entry is a hard `tools-error:` in pi).

## Safety hooks (`just export-pi-hooks`)

pi never evaluates a Claude Code hook manifest, so without this step every
guard in the marketplace is inert under pi. `scripts/generate-pi-hook-extension.py`
projects the safety subset into one pi extension that registers `pi.on(...)`
handlers and runs the original shell scripts unchanged (#2634):

```bash
just export-pi-hooks    # -> dist/pi/extensions/plugin-hooks/{index.ts,hook-scripts/}
just install-pi-hooks   # -> ~/.pi/agent/extensions/plugin-hooks/ (auto-discovered)
```

`setup-pi` installs them too. Both hook recipes take trailing plugin
names (`just install-pi-hooks ~/.pi/agent/extensions git-plugin`) and then
project only the hooks those plugins own. To try it without installing, pass the
generated file with `pi -e dist/pi/extensions/plugin-hooks/index.ts`. Undo an
install by deleting `~/.pi/agent/extensions/plugin-hooks`.

| Claude Code event | pi event | Behaviour |
|---|---|---|
| `PreToolUse` | `tool_call` | exit 2 or JSON `deny` returns `{ block: true, reason }`; JSON `ask` calls `ctx.ui.confirm()` and blocks when pi has no UI (`-p`, `--mode json`/`rpc`); `updatedInput.command` rewrites a `bash` call |
| `PostToolUse` | `tool_result` | exit-2 stderr, a block reason or `additionalContext` is appended to the tool result |
| `SessionStart` | `session_start` | `additionalContext` (or plain stdout) is queued with `pi.sendMessage(..., { deliverAs: "nextTurn" })` |

Manifests are read from **both** `<plugin>/hooks.json` and inline
`.claude-plugin/plugin.json` `hooks`. Eight plugins declare hooks only inline,
hooks-plugin among them, and hooks-plugin holds the safety guards; the OpenCode
exporter reads `hooks.json` alone and misses them (#2724). The scripts see
Claude Code's stdin shape: pi's `read`/`write`/`edit` become `Read`/`Write`/`Edit`
with an absolute `file_path`, and a multi-edit's `edits[]` is joined into
`old_string`/`new_string` so content-scanning hooks see every replacement.
Matching hooks run concurrently and their results are read in declaration
order, so the first block wins. A script that is missing, crashes or times out
fails open.

**What is exported.** Only hooks named in the generator's `PI_SAFETY_ALLOWLIST`:
branch protection, the Bash safety blocks (`bash-safety.sh`: broad staging,
`git reset --hard`, the `push -u` footgun, network
content piped to a shell, fork bombs, `chmod 777`, block-device writes), secret
protection, repo-deletion safety, the external-PR
merge guard, the branch-base guard, the three git-plugin PR/branch guards named
in #2634, the terraform apply gate, both kubectl guards, the force-push guard,
and the git drift probe with the aggregator that delivers its findings. Every
other hook is skipped **by name** and listed in the generator's report and in
the extension's header. Three skips are deliberate rather than
unclassified:

- `bash-antipatterns.sh` holds tool-hygiene blocks whose remedy text names
  Claude Code's `Read`/`Edit`/`Write` tools. Its safety blocks were split into
  `bash-safety.sh`, which is exported (#2788).
- `auto-checkpoint.sh` writes stash entries that only the `Stop` hook
  `git-stash-reminder.sh` surfaces, and `Stop` has no pi mapping here.
- The drift probes other than git-plugin's, and session-plugin's two nudges
  (#2661), stay out until they are classified.

`--allow <plugin>/<script>` adds an allowlist entry for one run. `Stop`,
`PreCompact`, `PermissionRequest`, `TaskCompleted` and prompt/agent hooks have
no pi equivalent and are reported as skipped.

### Verifying it landed

`scripts/tests/test-export-pi-hooks.sh` executes the generated extension under
`node` with a stub `pi`: a fixture pins each mapping above, and the real-repo
half drives pi's `read` of `.env` through the real `secret-protection.sh` and
asserts the block. Loading it in a live pi 0.85.1 RPC session
(`pi --mode rpc --no-session -ne -e …/index.ts`, no prompt, so no model call)
produced no extension error, and `session_start` ran the git drift probe,
which wrote its signal file under pi's session id.

## Out of scope (deferred)

- **Prompt templates.** Nothing in the marketplace uses that surface yet.

## Related

- [`../adapters/README.md`](../adapters/README.md) § pi — the adapter (source of truth for skill discovery)
- [`../adapters/CUTOVER.md`](../adapters/CUTOVER.md) — the eval gate that authorized retiring the tier installer
- [`adrs/0022-adapter-over-export-for-foreign-harnesses.md`](adrs/0022-adapter-over-export-for-foreign-harnesses.md) — adapter-over-export decision
- [`opencode-export.md`](opencode-export.md) — the sibling harness: same adapter for skills, plus its own subagent/hook export
- [`antigravity-export.md`](antigravity-export.md) § Parity with pi and OpenCode — the three harnesses side by side
- [pi custom-provider docs](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/custom-provider.md) — upstream `models.json` schema
- [pi-mcp-adapter](https://github.com/nicobailon/pi-mcp-adapter) and [pi-subagents](https://github.com/tintinweb/pi-subagents) — upstream READMEs for the two packages in § Extension surfaces
