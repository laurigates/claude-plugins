# OpenCode: adapter, agent/hook export, local-MLX orchestration

This repo's Claude Code skills, subagents, and hooks can run inside
[OpenCode](https://opencode.ai) against a **local** model served with MLX.

> **OpenCode 1.18.29 and later, including 2.x.** One adapter entry and one set of
> hook plugins serve both majors: each file's default export carries `server`
> for OpenCode 1 and `setup` for OpenCode 2. Run live in 1.18.29, 1.19.6, 2.1.4
> and 2.6.7 ([#4173](https://github.com/laurigates/claude-plugins/issues/4173)).
> `opencode-ai` is the npm package of 1.x, `@opencode/cli` that of 2.x.

Three surfaces, three mechanisms — they are not interchangeable:

| Surface | How it reaches OpenCode | Why |
|---------|-------------------------|-----|
| **Skills** | The **adapter** — a `search_skills` pull tool plus ranked top-k push injection ([`adapters/opencode/`](../adapters/README.md), ADR-0022) | OpenCode reads Claude Code `SKILL.md` natively but does not budget the listing. All ~400 marketplace skills cost ~34,000 standing tokens per turn; the adapter reaches the same corpus at ~600. |
| **Subagents** | [`scripts/export-opencode-agents.py`](../scripts/export-opencode-agents.py) | OpenCode does **not** auto-load `~/.claude/agents/`, and its agent schema has no `model`/`tools`/`maxTurns`. |
| **Hooks** | [`scripts/generate-opencode-hook-plugins.py`](../scripts/generate-opencode-hook-plugins.py) | OpenCode has no Claude Code hook surface at all; `command`-type PreToolUse/PostToolUse hooks become OpenCode JS plugins. |

> **Skills are no longer exported.** Until #2094 this pipeline ran
> [rulesync](https://github.com/dyoshikawa/rulesync) to convert every skill into
> a flattened `skills/` tree. OpenCode has since implemented the Agent Skills
> standard natively, so the *conversion* solved a problem that no longer exists
> — and the *flattening* was never free. The export is now offline, dependency-
> free, and touches neither skills nor npm.

`just setup-opencode` runs install + configure in one shot, prints the serve/run
next steps. `just setup-opencode git-plugin macos-plugin` limits it to
those plugins (§ 6).

## Pipeline overview

```mermaid
flowchart LR
    src["claude-plugins<br/>agents + hooks"] -->|just export-opencode| dist["dist/opencode/<br/>{agents,plugins,hook-scripts}"]
    dist -->|just install-opencode| cfg["~/.config/opencode/<br/>or .opencode/"]
    gen["just configure-opencode"] -->|opencode.json + orchestrator.md| cfg
    skills["claude-plugins<br/>~400 skills"] -.->|adapters/opencode<br/>read in place| oc
    mlx["mlx_lm.server<br/>:8080 /v1"] -->|OpenAI-compatible| oc
    cfg --> oc["opencode (TUI)"]
    classDef step fill:#4a9eff,color:#fff
    classDef serve fill:#ffa500,color:#000
    classDef adapt fill:#6ba6ff,color:#000
    class src,dist,cfg,gen step
    class mlx serve
    class skills adapt
```

The dotted edge is the point: skills are **read in place** from this checkout at
run time. Nothing is copied, so nothing goes stale.

## 1. Skills — the adapter

`just configure-opencode` registers the adapter for you. Both halves land
together in `opencode.json`:

```json
{
  "plugin": [
    ["/abs/path/to/claude-plugins/adapters/opencode", { "k": 5, "pins": [] }]
  ],
  "permission": { "skill": "deny" }
}
```

The entry names the **directory**. OpenCode 2 skips a file path, and
`just harness-sync opencode` rewrites an older `…/opencode/index.ts` entry, keeping
its options. OpenCode 2 also reads this OpenCode 1 shape of `plugin` and
`permission`.

- The **plugin entry** loads the binding: a `search_skills` tool the model can
  call, plus a per-turn injection of the top-`k` skills ranked against the
  request.
- The **`permission.skill: "deny"`** line suppresses OpenCode's own
  `<available_skills>` block *and* its native `skill` tool. Without it the model
  gets two competing skill surfaces and pays the full uncapped listing anyway —
  it is not optional polish.

Prerequisite for OpenCode 1: `cd adapters && bun install` (the binding resolves
`@opencode-ai/plugin` from `adapters/node_modules`; OpenCode's own
background-install does not cover a checkout-resident plugin).

```
just harness-sync opencode            # fix whatever is missing or outdated, and report it
just oc-adapter-check                 # the same checks without changing anything
just oc-adapter-register              # wire into an EXISTING hand-tuned opencode.json
just oc-adapter-unregister            # reverse it
just eval-adapter                     # retrieval eval (BM25-only smoke)
```

`configure-opencode` writes the entry into a config it generates; it refuses to
clobber an existing `opencode.json`, so `oc-adapter-register` is the path for a
hand-tuned one. Both write the plugin entry and the deny together, and
`oc-adapter-unregister` removes both — leaving one behind is the failure mode
worth avoiding in either direction.

### The trade-off `permission.skill: "deny"` makes

The adapter indexes **this checkout**. Denying the native `skill` tool therefore
also hides any personal skills you keep in `~/.claude/skills/`. If you have
those and want them, pass `--no-adapter` to `configure-opencode` and accept the
uncapped listing, or move them into the marketplace where the adapter can rank
them.

### Claude Code variables in OpenCode

Claude Code substitutes `${CLAUDE_SKILL_DIR}` and `${CLAUDE_SESSION_ID}` into a
skill's text before the model sees it, and sets `${CLAUDE_PLUGIN_ROOT}` to the
skill's plugin directory. OpenCode does none of this, so without the adapter
`bash "${CLAUDE_SKILL_DIR}/../../scripts/ensure-udas.sh"` runs as
`bash "/../../scripts/ensure-udas.sh"`. Around 60 skills the adapter surfaces
reference one of the three. The binding's `tool.execute.before` hook rewrites
the `bash` call before it runs, using the resolver it shares with the pi
binding ([`docs/pi-export.md`](pi-export.md) § Claude Code variables in pi).
Skill text is untouched.

| Step | Behaviour |
|---|---|
| Record | A `read` of a `*/SKILL.md` records that directory for the session. OpenCode's `read` takes `filePath`; a relative path resolves against the instance directory |
| Resolve | Every `${CLAUDE_SKILL_DIR}/<rel>` must exist under the chosen directory, and every `${CLAUDE_PLUGIN_ROOT}/<rel>` under its plugin directory (`<plugin>/skills/<name>` → `<plugin>`). The session's read history is tried first (most recent first), then every indexed skill |
| Rewrite | `output.args.command` gets one line, `export CLAUDE_SKILL_DIR='…' CLAUDE_PLUGIN_ROOT='…' CLAUDE_SESSION_ID='…'`, prepended in place, carrying only the variables the command references. Commands that reference none of them pass through unchanged |
| Block | No candidate matches, or several indexed skills match different real files: the hook throws, OpenCode fails the call before it runs, and the model receives the reason, which tells it to substitute the absolute directory itself |

Three OpenCode specifics:

- **The rewrite shows in the transcript.** OpenCode passes the same `args`
  object to the hook, the tool, and the stored tool input, so the `export`
  line is visible. (pi clones the arguments, so there it is not.) OpenCode's
  shell permission scan collects only command nodes, and `export …` parses as
  a declaration, so the line adds nothing to a permission prompt.
- **`CLAUDE_SESSION_ID` is hashed from OpenCode's session id.** `ses_…` ids
  begin with a time-ordered segment, so the raw id's first eight characters,
  which `task-claim` and `git-coworker-check` use as an agent identity, would
  collide between sessions started close together.
- **The transcript hint is the raw session id.** OpenCode keeps sessions in
  its database rather than in files, so there is no `PI_SESSION_FILE`
  equivalent. A `shell.env` hook sets `OPENCODE_SESSION_ID` (the raw `ses_…`
  id) on every `bash` call, and `session-distill`'s collector reads the
  session through `opencode export` (#2725, see
  [`plugins/session-plugin/README.md`](../plugins/session-plugin/README.md#transcript-sources)).

Under OpenCode 2 the shell tool is `shell`, `read` takes `path`, and
`OPENCODE_SESSION_ID` is set by OpenCode itself; the rewrite is the same.

Verified against the OpenCode v1.18.3 source (`session/tools.ts`,
`tool/shell.ts`, `plugin/index.ts`), in live 1.18.29, 1.19.6, 2.1.4 and 2.6.7
sessions, and by the stubbed hook tests in
`adapters/tests/opencode-binding.test.ts` and `opencode-v2.test.ts`.

### Session nudges

session-plugin's two nudges are Claude Code `SessionStart` and `Stop` hooks.
The hook export below skips both events, so without the adapter they never
fire. The binding runs them itself (`adapters/opencode/session-nudges.ts`,
#2802), sharing the gates and offer text with the pi port
([`docs/pi-export.md`](pi-export.md#session-nudges)) through
`adapters/core/session-nudges.ts`:

| Nudge | OpenCode event | Behaviour |
|---|---|---|
| Spinup | `session.created` | Runs `plugins/session-plugin/hooks/session-spinup-nudge.sh` unchanged with Claude Code's SessionStart stdin, `session_id` set to the derived `CLAUDE_SESSION_ID`. Subagent sessions (`parentID` set) are skipped. OpenCode reports no start reason, so the first root session the instance sees is `startup` and a later one is `/new`, passed as Claude Code's `clear`, which the hook ignores. The hook's `additionalContext` is pushed onto the session's system prompt in `experimental.chat.system.transform` on every request until the session next goes idle |
| End | `session.status` idle, or the deprecated `session.idle` | The Stop hook's gates over `client.session.messages`: six user turns not counting synthetic or ignored text, a wind-down phrase in the latest one, the assistant's last text not ending in a question or proposing a next step, no `session-wrap`/`session-end`/`session-distill` already loaded (by a `read` of its `SKILL.md` or OpenCode's `skill` tool), not a subagent session, and taskwarrior on `PATH` or a `.claude/rules/` or justfile to capture into. The offer goes out with `client.session.promptAsync` as a synthetic text part, with the agent, model and variant of the latest user message, and starts one more turn |

The spinup context is not sent as a stored message, because a `noReply` prompt
adds a user message and the next step then runs on that message's model, the
default one rather than the one the user picked. Each nudge fires at most once
per session: the spinup hook keeps its own state file, and the end offer is
persisted with a `metadata.sessionPluginNudge` marker, so a restarted instance
does not offer twice. `"sessionNudges": false` in the plugin options turns both
off. `adapters/tests/opencode-session-nudges.test.ts` reads
`session-end-nudge.sh` and fails when the phrase lists, thresholds or offer
text diverge.

OpenCode 2 loads a plugin after the first `session.created` event, so there the
spinup hook runs on a session's first request (`ctx.session.hook("context")`), and
every new root session counts as `startup`, because one background service
outlives many launches. The end gates run when an execution ends
(`session.execution.succeeded`, `failed` or `interrupted`), and the offer is a
`ctx.session.synthetic` message.

Verified against the OpenCode v1.18.3 and v1.19.5 source (`plugin/index.ts`,
`session/status.ts`, `session/prompt.ts`) and the server docs'
`/session/:id/prompt_async` route, and in live 2.1.4 and 2.6.7 sessions; the end
nudge is not yet exercised in a live OpenCode 1 session.

### Why the adapter rather than a copy — the measurement

Measured 2026-08-24 against OpenCode 1.17.16 (full method and arms in
[`adapters/CUTOVER.md`](../adapters/CUTOVER.md) §8):

| | Standing cost per turn |
|---|---|
| Native listing, 382 skills installed flat | **33,856 tokens** (~88.3/skill) |
| Adapter (`search_skills` + top-5 injection) | **~600 tokens** |

The per-skill figure is a delta between 0/100/382-skill arms, tokenized with the
real tokenizer of the model the generated `opencode.json` targets — not a
chars/4 estimate. That measurement was #2094's last open prerequisite; the
retrieval gate had already frozen on 2026-07-22 at `main_hit_at_k_min = 0.57`
(measured 0.6727).

## 2. Agents and hooks — the export

```
just export-opencode
```

Produces `dist/opencode/{agents,plugins,hook-scripts}/`. Offline, no npm, no
network.

| Surface | Fidelity |
|---------|----------|
| **Subagents** | Structural — `name`, `description`, and the prompt body survive; `model`, `tools`, `maxTurns`, `color`, and dates are dropped (OpenCode's agent schema has none of them). An agent with no `description` is **skipped and reported**, never emitted bare: OpenCode routes subagents by description, so a description-less agent is one the model can never select. |
| **Hooks** | `command`-type **PreToolUse / PostToolUse** only — see [Hooks](#hooks). `prompt`/`agent` hooks and SessionStart / PreCompact have no OpenCode equivalent and are skipped with a per-plugin report. |

Regression guard:
[`scripts/tests/test-export-opencode-agents.sh`](../scripts/tests/test-export-opencode-agents.sh)
asserts the frontmatter shape, that the body survives verbatim, that a
description-less agent is skipped loudly — and that the export still emits **no**
`skills/` tree and invokes no `bunx`/`npx`/rulesync step. Both of those are
silent regressions otherwise: a re-added skills tree costs 34k tokens a turn
without erroring, and a reintroduced network step fails only in CI and the
sandbox.

### Hooks

OpenCode has no Claude Code hook surface, so
[`scripts/generate-opencode-hook-plugins.py`](../scripts/generate-opencode-hook-plugins.py)
(issue [#1605](https://github.com/laurigates/claude-plugins/issues/1605))
projects each plugin's hooks into an OpenCode JS plugin. It scans every
`plugins/*-plugin` directory for both declaration sites (issue
[#2724](https://github.com/laurigates/claude-plugins/issues/2724)): a bare
`<plugin>/hooks.json`, and the `hooks` value of `.claude-plugin/plugin.json`,
which is either an inline object (hooks-plugin, feedback-plugin,
kubernetes-plugin and five SessionStart/Stop-only plugins) or a path such as
`"./hooks.json"` (read once, not twice). Each `PLUGIN=` line of the export
output names its `SOURCE=`, and `HOOK_PLUGINS_SCANNED` counts every plugin that
declares hooks at either site:

```
dist/opencode/
  plugins/<plugin>-hooks.js            # one OpenCode plugin per hook-bearing plugin
  hook-scripts/<plugin>/hooks/*.sh     # the referenced scripts, copied
  hook-scripts/<plugin>/hooks/lib/     # helper library, when a script uses it
  hook-scripts/<plugin>/hooks/<helper> # sibling helpers a script runs by name
```

The generated JS resolves its scripts relative to itself
(`../hook-scripts/<plugin>/`) and exports `CLAUDE_PLUGIN_ROOT` at that root, so
the scripts run unmodified. The two trees must travel together —
`install-opencode.sh` copies both.

A script's own dependencies ship with it (PR
[#3046](https://github.com/laurigates/claude-plugins/pull/3046) review). Most
hooks source a helper with `|| exit 0` or call it without checking it exists, so
a missing helper turns the hook into a silent no-op rather than an error. For
each copied script, and transitively for each helper it pulls in, the
generator copies:

| Dependency | Detected by | Example |
|------------|-------------|---------|
| The plugin's whole `hooks/lib/` | The script mentions `lib/` or a `"lib"` path segment | `bash-antipatterns-teach.sh` → `lib/command-views.sh` |
| Another plugin's `hooks/lib/` | `<other>-plugin/hooks/lib/` in the script | (same rule as the pi export) |
| A sibling file in the same `hooks/` dir | Its file name on a non-comment line, and the file exists | `workflow-scale-guard.sh` → `workflow-scale-estimate.py` → `lib/workflow-scale-parse.cjs`; `blueprint-doc-change.sh` → its three dispatch targets |

The two `lib/` rules are the ones
[`generate-pi-hook-extension.py`](../scripts/generate-pi-hook-extension.py)
`copy_scripts` uses, so both exports ship the same library tree. Each `PLUGIN=`
line reports `LIBS=` and `HELPERS=` when it copied any, and the summary adds
`COPIED_HELPERS=` and `COPIED_LIB_DIRS=`.

A malformed `plugin.json` or `hooks.json` no longer aborts the export: it prints
`PLUGIN=<name> PARSE-ERROR=<file>: <error>` and the run continues. A `hooks`
pointer that escapes the plugin dir or names a missing file prints
`PLUGIN=<name> POINTER-SKIP=<ref> reason=...`. Either one sets `STATUS=WARN`,
counted in `PARSE_ERRORS=` and `POINTER_SKIPS=`.

| Claude Code | OpenCode 1 (OpenCode 2) | Semantics |
|-------------|----------|-----------|
| `PreToolUse` command hook | `tool.execute.before` (`execute.before`) | exit 2 or JSON `permissionDecision: "deny"` → **throw** (blocks the call); `"ask"` → `console.warn` + allow (OpenCode has no prompt-from-hook) |
| `PostToolUse` command hook | `tool.execute.after` (`execute.after`) | exit-2 stderr / JSON `decision: "block"` reason / `additionalContext` appended to the model-visible tool output |
| `prompt` / `agent` hooks | — | skipped: OpenCode has no model-evaluation hook (by design) |
| `SessionStart` / `PreCompact` | — | skipped: no context-injection equivalent. session-plugin's SessionStart and Stop nudges run from the adapter instead (§ [Session nudges](#session-nudges)) |

Matchers translate too: bare tool names (`Bash` → `bash`, `shell` in OpenCode
2), path-scoped forms (`Write(docs/prds/**)` → `write` + glob on `filePath`,
`path` in OpenCode 2), and `Skill(name)`
(→ the `skill` tool). A bare name with no OpenCode tool (`SlashCommand`,
`Workflow`) passes through verbatim and never matches; it is reported as a
`NOTE` line. A hook about a Claude Code feature OpenCode lacks, such as
agent-patterns-plugin's worktree warning, is skipped by name
(`CLAUDE_CODE_ONLY_SCRIPTS` in the generator). Everything that cannot export is reported per plugin on
the export output **and** in the generated file's header comment. A script
that goes missing at runtime **fails open** (`console.error` + allow) rather
than blocking every matched call.

> Note the interaction with the adapter: a `Skill(name)` matcher targets
> OpenCode's native `skill` tool, which `permission.skill: "deny"` disables. Such
> a hook is inert under the adapter flow.

Regression guard: [`scripts/tests/test-export-opencode-hooks.sh`](../scripts/tests/test-export-opencode-hooks.sh)
asserts every referenced script resolves, blocking semantics survive, no
literal `${CLAUDE_PLUGIN_ROOT}` reaches generated code, prompt hooks stay
skipped, inline plugin.json hooks and `./hooks.json` pointers are both
discovered, `lib/` and sibling helpers are copied (including hooks-plugin's
`lib/command-views.sh` and `workflow-scale-estimate.py`), a malformed
`plugin.json` is reported without stopping the export, and a generated plugin
blocks, annotates and fails open through both `server` and `setup`.

## 3. Serve the model

OpenCode talks to any OpenAI-compatible `/v1` endpoint. Serve a local model with
[mlx-lm](https://github.com/ml-explore/mlx-lm):

```
uv tool install mlx-lm
just serve-opencode-model
```

`serve-opencode-model` runs `mlx_lm.server --model <model> --port <port>` with
the configured defaults. Override per invocation:

```
just opencode_model=mlx-community/Qwen3-30B-A3B-4bit opencode_port=8080 serve-opencode-model
```

Verify it's up:

```
curl -s localhost:8080/v1/models
```

The response should list your model id. The model id is **your** choice — any id
your local `mlx_lm.server` exposes (an MLX MoE like `Qwen3-30B-A3B`, a 4-bit
community quant, etc.). It is a recipe variable, not a fixed value.

## 4. Provider config

`just configure-opencode` generates this `opencode.json` (real OpenCode schema):

```json
{
  "$schema": "https://opencode.ai/config.json",
  "provider": {
    "mlx-local": {
      "npm": "@ai-sdk/openai-compatible",
      "name": "Local MLX",
      "options": { "baseURL": "http://127.0.0.1:8080/v1" },
      "models": { "<model-id>": { "name": "<model-id>" } }
    }
  },
  "plugin": [
    "@openspoon/subtask2", "opencode-pty", "@tarquinen/opencode-dcp",
    ["/abs/path/to/claude-plugins/adapters/opencode", { "k": 5, "pins": [] }]
  ],
  "permission": { "skill": "deny" },
  "model": "mlx-local/<model-id>",
  "default_agent": "orchestrator",
  "lsp": true,
  "agent": {
    "build": {
      "permission": {
        "bash": {
          "go test *": "allow", "npm test": "allow", "pytest*": "allow",
          "cargo test*": "allow", "just test*": "allow",
          "git status*": "allow", "git diff*": "allow", "git log*": "allow",
          "*": "ask"
        }
      }
    }
  }
}
```

Note the `plugin` array mixes **strings** (npm packages) and **`[path, config]`
tuples** (checkout-resident plugins with options). Both forms are valid.

OpenCode 2 (checked with 2.6.7) logs `failed to load plugin` for
`@openspoon/subtask2` and `opencode-pty`, which export no version 2 plugin, and
carries on. `OPENCODE_PLUGINS="@tarquinen/opencode-dcp" just setup-opencode`
leaves them out of a new config.

The `agent.build.permission.bash` block is a `{pattern: allow|ask|deny}` map
(OpenCode's real shape — **not** `permissions`/`file_edits`/`{allow:[]}`, see
Gotchas). It lets the built-in `build` agent run test/status commands without a
permission prompt during the orchestrator's fan-out, while everything else still
falls through to `"*": "ask"`. Tune the patterns via the generated config.

`<model-id>` and the port come from the `opencode_model` / `opencode_port`
recipe variables; `--adapter-k` tunes the injection budget and `--no-adapter`
skips the adapter entirely. The generator is **non-destructive**: if
`opencode.json` already exists it writes `opencode.json.opencode-sample` instead
and prints a merge hint, so a hand-tuned config is never clobbered.

## 5. Orchestrator agent

`configure-opencode` also writes `agents/orchestrator.md` — a read-only primary
agent that decomposes a request and fans out to the exported subagents:

```markdown
---
description: Central router that decomposes a request and delegates to specialized subagents concurrently.
mode: primary
model: mlx-local/<model-id>
temperature: 0.1
permission:
  edit: deny
  bash: deny
  webfetch: deny
  write: deny
---

# The Orchestrator
You analyze the request, inspect project topology read-only (read/glob/grep/list),
and dispatch specialized subagents via the `task` tool — issuing multiple `task`
calls in one turn for independent work. You never edit files or run bash directly.
```

Why `permission:` and not `tools:`: OpenCode's agent frontmatter uses a
`permission:` map (`allow` / `ask` / `deny` per built-in capability). The
`tools:` form is a deprecated `name: bool` map, not a YAML list. The orchestrator
denies `edit` / `write` / `bash` / `webfetch` so it can only read and delegate —
the actual file edits and shell work happen inside the subagents it dispatches
with the built-in `task` tool.

OpenCode's built-in tools are: `read, write, edit, glob, grep, list, bash, task,
skill`. Under the adapter flow `skill` is denied and replaced by
`search_skills`.

## 6. Install + run

```
just setup-opencode                                # global  → ~/.config/opencode
OPENCODE_CONFIG=.opencode just setup-opencode      # project → ./.opencode
just setup-opencode git-plugin macos-plugin        # only these plugins
```

`setup-opencode` = `install-opencode` (copies `agents/`, `plugins/`, and
`hook-scripts/` **additively** — your own agents/plugins are preserved, also an
agent with the name of ours, which is listed as `KEPT=`) +
`configure-opencode`, then prints the serve + run next steps. The target
directory comes from `OPENCODE_CONFIG`; the recipes take plugin names, not a
positional target.

### Limiting setup to named plugins

With plugin names, all three surfaces are limited to those plugins:

| Surface | What changes |
|---|---|
| Skills | `"plugins": [...]` in the adapter's options object in `opencode.json`; the adapter indexes only those plugins' skills |
| Subagents | `install-opencode --plugin` installs only their agents |
| Hooks | only their `<plugin>-hooks.js`; a selection with no hooks installs none |

`configure-opencode` never overwrites an existing `opencode.json`, so
`setup-opencode` then runs `scripts/set-adapter-plugins.sh`, which edits only
the adapter entry's `plugins` key in the live file (through a symlink, keeping
the file's mode). A bare-string adapter entry becomes a `[path, {plugins}]`
tuple. `setup-opencode` registers the adapter first when the file has no entry for it. Run with no
names, it removes that key, so an unscoped re-run indexes every plugin again. It
then runs `just harness-sync opencode` ([`harness-sync.md`](harness-sync.md)),
which removes agents and hook plugins it installed for a wider scope and keeps
yours. A name that is not a plugin directory exits 2
before anything is written; a selected plugin with no agents or hooks is not an
error.

> **Install into ONE scope only.** OpenCode *merges* global
> (`~/.config/opencode`) and project (`./.opencode`) agents and plugins, so
> installing this marketplace into both loads every agent twice and registers
> each hook plugin twice. `install-opencode` drops a
> `.claude-plugins-opencode-receipt` marker in each scope it installs into and
> emits `STATUS=WARN` + a `FIX=` remediation line if the complementary scope
> already carries one. Pick global *or* project; to switch, remove the other
> scope's `agents/`, `hook-scripts/`, generated `plugins/*-hooks.js`, and
> receipt first.

Then:

```
cd <project>
opencode
```

- Run `/init` once to have OpenCode write an `AGENTS.md` for the project.
- Switch agents with **Tab** or the `/agents` picker — reach `orchestrator` there
  (and it's the `default_agent`, so it's selected on launch).

## 7. Recommended ecosystem plugins

OpenCode has a community plugin ecosystem that can sharpen the orchestrated
local-model workflow. Every plugin below was **verified against npm / GitHub /
opencode.ai/docs** — AI-suggested OpenCode plugin lists have a high fabrication
rate, so names and install mechanisms here are the real ones, not the
brainstormed forms.

### How plugins load

A plugin is a JS/TS module. Three load paths:

- **npm package** listed in the `"plugin": [...]` array of `opencode.json` —
  bare (`opencode-pty`), scoped (`@openspoon/subtask2`), or version-pinned
  (`opencode-vibeguard@0.1.0`). OpenCode auto-installs them with Bun on startup.
- **Absolute path**, optionally as a `[path, config]` tuple — how the
  skill-discovery adapter is registered. Not auto-installed; its own
  dependencies must already be resolvable (hence `cd adapters && bun install`).
- **Local file** under `.opencode/plugins/` (project) or
  `~/.config/opencode/plugins/` (global) — how the generated hook plugins load.

There is **no `github:user/repo` shorthand** and **no central registry** —
discover plugins by searching npm for the `opencode-plugin` keyword.

### Baked-in defaults

`just configure-opencode` writes a small, curated `plugin:` array (overridable
via `OPENCODE_PLUGINS` or `just opencode_plugins="…" configure-opencode`):

| Plugin (npm) | Why it's a default |
|--------------|--------------------|
| `@openspoon/subtask2` | The only orchestration plugin installable via the npm `plugin:` array. Adds flow-control over `/commands` and **verifies a subtask's output against the codebase before merging it back** — directly strengthens the orchestrator's fan-out. |
| `opencode-pty` | Runs background/interactive processes (dev servers, test watchers, REPLs) in a pseudo-terminal and can send input (e.g. answer a `y/n` prompt), so a subagent doesn't hang on the synchronous built-in `bash` tool. |
| `@tarquinen/opencode-dcp` | **Dynamic context pruning** — dedupes repeated tool outputs and exposes a model-invokable `compress` tool, stretching a local model's smaller context window. The GitHub repo name `opencode-dynamic-context-pruning` is the **same package**; never list a second copy. |

All three are npm, no API key required, self-host-friendly.

> **Note on `opencode-skills`:** not a default, and now actively wrong — the
> adapter is the skill surface, and a second one would re-introduce the
> duplicate-listing problem `permission.skill: "deny"` exists to remove.
> `opencode-gemini-auth` is likewise not a default: it is a Gemini *auth* plugin
> with no value in a pure-local MLX setup.

### Opt-in npm plugins

Add these to your own `plugin:` array (or `OPENCODE_PLUGINS`) if they fit:

| Plugin (real npm name) | What it does | Caveat |
|------------------------|--------------|--------|
| `@nick-vi/opencode-type-inject` | Injects TS/Svelte type signatures into file reads so the model skips whole source files (token saver). | TypeScript/Svelte only. Note the scoped name — bare `opencode-type-inject` is **not** the install string. |
| `opencode-scheduler` | Schedules `opencode run` jobs on the OS-native scheduler (launchd / systemd timers / Task Scheduler, cron as fallback) for overnight maintenance. | Cross-platform — **not** macOS/launchd-only as sometimes claimed. |
| `opencode-vibeguard` | Redacts secrets/PII to placeholders before context reaches the model, restores locally. | Early `v0.1.0`. Mainly valuable when mixing local + an **external** API; low value for a pure-local setup. Alternative: `opencode-secret-redactor`. |
| `@f97/opencode-morph-fast-apply` / `@morphllm/opencode-morph-plugin` | Morph "fast apply": lazy edit markers (`// ... existing code ...`) for ~10× faster code patching. | **Requires an external Morph API key** — this breaks a fully-self-hosted-via-mlx setup. Opt in only if you accept an external apply service. Bare `opencode-morph-fast-apply` is a GitHub repo name, not the npm install string. |

### Already covered — do not double-install

`@tarquinen/opencode-dcp` (dynamic context pruning) is a **baked-in default**
(see the defaults table above). The frequently-suggested
`opencode-dynamic-context-pruning` is the **same package** — that's the GitHub
repo name; `@tarquinen/opencode-dcp` is its npm name. Do not add a second copy to
`OPENCODE_PLUGINS` or a hand-tuned `plugin:` array.

### OCX plugins (third-party CLI/registry)

Three real orchestration plugins by `kdcokenny` are distributed via the
third-party **OCX** CLI + registry (`registry.kdco.dev`), **not** the npm
`plugin:` array — so they're a separate, explicitly opt-in path with a
third-party trust dependency. They write into `.opencode/plugin/`.

```
just install-opencode-ocx        # installs worktree + background-agents via OCX
```

| OCX plugin | Recipe installs it? | Notes |
|------------|---------------------|-------|
| `worktree` | ✅ | Per-session git worktrees so parallel agents avoid branch collisions. Complements our `agent-coworker-detection` discipline. |
| `background-agents` | ✅ | Async task delegation; persists sub-agent results to disk so they survive context compaction. |
| `opencode-workspace` | ❌ **excluded by design** | Bundles its own researcher/coder/scribe/reviewer agents + DCP + worktrees (16 components). **Overlaps and competes with the agents + orchestrator we already export** — prefer ours. Documented here for awareness; `install-opencode-ocx` deliberately skips it. |

`install-opencode-ocx` requires the OCX CLI on `PATH` (it does not install OCX
itself); without it the recipe prints a prerequisite hint and exits cleanly.

### Verified-vs-claimed corrections

So the fabrication-prone forms aren't re-adopted:

| Suggested form | Reality |
|----------------|---------|
| `opencode-dynamic-context-pruning` as a *new* install | Same package as the already-installed `@tarquinen/opencode-dcp` — redundant. |
| bare `opencode-type-inject` | Scoped: `@nick-vi/opencode-type-inject`. |
| bare `opencode-morph-fast-apply` | `@f97/opencode-morph-fast-apply` or `@morphllm/opencode-morph-plugin`; **needs a Morph API key**. |
| `opencode-scheduler` = macOS/launchd-only | Cross-platform (launchd/systemd/cron fallback). |
| `background-agents` / `workspace` / `worktree` via npm `plugin:` array | OCX-distributed (`registry.kdco.dev`), not npm; `workspace` overlaps our exported agents. |

## Gotchas — common-but-wrong config

A plausible-looking config that does **not** work in OpenCode. If you're adapting
a brainstorm or an older snippet, check it against this table:

| Looks right | Actually | Use instead |
|-------------|----------|-------------|
| `"providers": { id: { api_base, api_key }}` | No such keys | `"provider": { id: { "npm", "options": { "baseURL" }, "models" }}` |
| `"attention": { enabled }` in `opencode.json` | Lives in `tui.json` | Omit from `opencode.json` |
| `tools:` as a YAML list in agent frontmatter | `tools:` is a deprecated `name: bool` map | `permission:` map (`allow`/`ask`/`deny`) |
| `"permissions": { "file_edits": ..., "bash": { "allow": [...], "default": ... }}` | No such keys; this is a brainstorm shape | `"permission": { "edit": ..., "bash": { "go test *": "allow", "*": "ask" }}` (singular key, `edit` not `file_edits`, bash is a pattern→verdict map) |
| Config-level `"agents": { ... }` (plural) | The opencode.json key is singular | `"agent": { "build": { ... }}` (directories are plural `agents/`; the JSON key is singular `agent`) |
| `"tools": { "skill": false }` to hide the native listing | Deprecated surface, normalized into `permission` | `"permission": { "skill": "deny" }` |
| Copying `skills/` into the OpenCode config dir | ~34,000 standing tokens/turn, and it merges with the adapter's injection | Register the adapter (`just oc-adapter-register`) |
| `get_symbols_overview` builtin tool | Not a builtin | Builtins: `read, write, edit, glob, grep, list, bash, task, skill` |
| `Leader+Down` / arrow keys to switch subagents | Unverified keybinds | **Tab** or `/agents` |
| Hardcoding *any* model id as if it's universal | The id must match what *your* `mlx_lm.server` exposes | Set your own MLX model id via `opencode_model` (verify with `curl localhost:8080/v1/models`) |

## Limitations

- **Agent orchestration metadata does not survive** — `model`, `tools`, and
  `maxTurns` have no place in OpenCode's agent schema. The generated
  `orchestrator.md` re-establishes a primary agent by hand; exported subagents
  keep only their prompt + description.
- **Hook export is partial by platform design** — `prompt`/`agent` hooks and
  SessionStart / PreCompact command hooks have no OpenCode equivalent and are
  skipped with a per-plugin report; PreToolUse `permissionDecision: "ask"`
  degrades to a non-blocking warning (see [Hooks](#hooks)).
- **The adapter reads this checkout** — skills are not copied, so OpenCode needs
  the checkout present at the registered path, and personal `~/.claude/skills/`
  are hidden while `permission.skill: "deny"` is set.
- **Local-model capability** — a local MLX model is smaller than a frontier
  model; complex orchestration may need a larger quant or a stronger model id.

## Related

- [`adapters/README.md`](../adapters/README.md) — the adapter: bindings, ranker, eval harness
- [`antigravity-export.md`](antigravity-export.md) § Parity with pi and OpenCode — the three harnesses side by side
- [`adapters/CUTOVER.md`](../adapters/CUTOVER.md) — the frozen retrieval gate (§1) and the OpenCode token calibration (§8)
- [`docs/adrs/0022-adapter-over-export-for-foreign-harnesses.md`](adrs/0022-adapter-over-export-for-foreign-harnesses.md) — why an adapter rather than an export
- [`scripts/export-opencode.sh`](../scripts/export-opencode.sh) — agent + hook export driver
- [`scripts/export-opencode-agents.py`](../scripts/export-opencode-agents.py) — subagent projection
- [`scripts/generate-opencode-hook-plugins.py`](../scripts/generate-opencode-hook-plugins.py) — plugin hooks (hooks.json or inline plugin.json) → OpenCode JS plugin generator
- [`scripts/tests/test-export-opencode-agents.sh`](../scripts/tests/test-export-opencode-agents.sh) — agent-export + no-skills-tree regression guard
- [`scripts/tests/test-export-opencode-hooks.sh`](../scripts/tests/test-export-opencode-hooks.sh) — hooks-export regression guard
- [`scripts/install-opencode.sh`](../scripts/install-opencode.sh) — additive installer
- [`scripts/configure-opencode.sh`](../scripts/configure-opencode.sh) — config + adapter + orchestrator generator
- [`scripts/tests/test-configure-opencode.sh`](../scripts/tests/test-configure-opencode.sh) — schema + adapter-registration regression guard
- [OpenCode docs](https://opencode.ai/docs) — upstream source of truth for the schema
