---
created: 2025-12-20
modified: 2026-12-24
reviewed: 2026-09-16
paths:
  - "**/skills/**"
  - "**/SKILL.md"
---

# Skill Development

## Skills and Commands Unified (Claude Code 2.1.7+)

As of Claude Code 2.1.7, skills and slash commands have been merged into a unified system:

| Feature | Behavior |
|---------|----------|
| **Unified invocation** | Both skills and commands use `/name` syntax |
| **Auto-discovery** | Claude Code automatically discovers skills/commands |
| **Hot-reload** | Changes to skill/command files take effect immediately |
| **Skill tool** | A skill can invoke another skill through the `Skill` tool, which replaced `SlashCommand` |
| **Stacked invocation** (2.1.199+) | `/skill-a /skill-b do XYZ` loads all leading skills in one line, up to 5 |

### Hot-Reload

Skills and commands are reloaded automatically when modified:
- No need to restart Claude Code
- Changes take effect on the next invocation
- Useful for iterative development

### Re-scanning Skill Directories (2.1.152+)

Editing an existing skill hot-reloads, but **adding** a new skill directory needs a re-scan:

| Trigger | Effect |
|---------|--------|
| `/reload-skills` command | Re-scans skill directories without restarting the session |
| `SessionStart` hook returning `reloadSkills: true` | Makes newly installed skills available in the same session |

Since 2.1.299 `/reload-skills` also re-sends the skill list to the model (skills vanishing from the list after `/rewind` was fixed in 2.1.301). Since 2.1.304 compaction re-sends the list on its own, `/reload-skills` sends only new or changed skills, and resumed and cloud sessions no longer re-send the whole list each time plugins reload at startup. A skill in an `--add-dir` folder whose name is already taken is offered as `<folder>:<name>` (2.1.309).

Use `/reload-skills` after scaffolding a new skill so it becomes invocable immediately. The `SessionStart` hook form is the way an installer hook (e.g. one that drops skills into place on session start) surfaces those skills without a restart.

### Nested `.claude/skills` Directories (2.1.178+)

Skills in **nested** `.claude/skills` directories (not just the project root) now load. When two skills collide on name across scopes, the skill is surfaced in disambiguated `plugin:name` form so both remain addressable. Combine with the project-root auto-load behavior in `.claude/rules/plugin-structure.md` (§ Local `.claude/skills` Plugins). Since 2.1.312 per-directory and `paths:` skills are also found after a Bash `cd` deeper into a git repo.

Nested loading has since narrowed, so do not tell a reader that a nested skill folder is always picked up:

| Version | Narrowing |
|---------|-----------|
| 2.1.319 | With the Bash sandbox on, `.claude/skills` folders below the starting folder load only when Claude Code starts there or `/cd`s there |
| 2.1.321 | `.claude/skills` folders inside `~/.claude/plugins` no longer load when Claude works on files there |
| 2.1.325 | `.claude/skills` folders in `--plugin-dir` plugins no longer load from a session started above them; start the session in the plugin folder when developing one locally |

Also in 2.1.323–2.1.325: scheduled tasks and `/loop` ask before running a skill that declares `allowed-tools` or hooks, so add `Skill(<name>)` to `permissions.allow` for an unattended run (2.1.325; `agentic-permissions.md` § Unattended Skills, Foreign Repos and Rule Scope). A skill's inline git commands stop at a prompt in bare-repository worktrees, `--separate-git-dir` and Android `repo` checkouts outside auto/bypass until allowed (2.1.323; 2.1.325 fixed the hard error there), and `/security-review` asks before Claude runs it. After safeguards stop a forked skill or workflow agent, Claude is told to retry with a narrower prompt or tell the user (2.1.323). A managed `strictPluginOnlyCustomization` lock on agents and skills takes effect in running sessions (2.1.325).

`PermissionRequest` hooks save `Skill(name:*)` allow rules outside local settings too since 2.1.331, which is one way to grant the `Skill(<name>)` allow that scheduled tasks and `/loop` need.

Discovery fixes in 2.1.326–2.1.329: a first skill, command or agent created mid-session is found immediately, and `/`, `/skills` and `/plugin` no longer show duplicate-name rows (2.1.326); a new skills, commands or agents folder is no longer missed when `--add-dir` names the working directory or the session starts in the home folder (2.1.329); `/status` lists broken agent, skill, command and output-style files (2.1.327). Skills with an inline `!` command that needs approval no longer fail to load in Code Mode under auto mode (2.1.326).

Also in 2.1.317–2.1.321: project skills, commands and agents no longer stay missing after their folder is removed and restored mid-session (`git stash`, entering a worktree) (2.1.321); a skill or command name containing a Bamum letter is refused, extending the 2.1.299 hidden-character rule (2.1.321); a slash command typed after leading whitespace runs instead of reaching Claude as text (2.1.319); a custom command that fails, or that only Claude can invoke, no longer prints nothing under `-p`/SDK (2.1.318); headless sessions reload mods in `.claude/skills` when files change, and `CLAUDE_CODE_PLUGIN_DIR_WATCH=0` turns that off (2.1.321).

### Hiding Bundled Skills (2.1.169+)

The `disableBundledSkills` setting and the `CLAUDE_CODE_DISABLE_BUNDLED_SKILLS` environment variable hide **bundled** skills, workflows, and built-in slash commands from the model. Use it to slim the model's tool surface to only project/plugin/user skills — e.g. when a curated plugin set should fully replace the built-ins, or to cut per-turn context cost. It hides the built-ins only; your own skills are unaffected.

### Invoking Another Skill

A skill can invoke another skill programmatically:

```markdown
## Execution

First, run the setup command:
Use the Skill tool to invoke `/configure:pre-commit`

Then proceed with...
```

Grant `Skill` in `allowed-tools`. A skill with `disable-model-invocation: true` cannot be invoked this way.

> **Note (2.1.223 end-state)**: Claude no longer auto-invokes `/verify` or `/code-review` on its own (2.1.215) — a skill that wants a review run must invoke it explicitly via the Skill tool. `/review` is now an alias of `/code-review`, which reuses the effort level last typed when invoked with none (2.1.223).

## Skill File Structure

Skills live in `<plugin-name>/skills/<skill-name>/SKILL.md` (or `skill.md`).

> **Save `SKILL.md` as UTF-8 without a byte-order mark (2.1.239 fix).** A leading BOM caused Claude Code to silently ignore the entire file (agent, skill, or command) before this fix — worth checking first if a skill mysteriously never loads.

> **`anthropic-skills` is a reserved namespace (2.1.283).** Skill folders, command files and workflow commands in the `anthropic-skills` namespace do not load. Do not name a plugin or skill namespace `anthropic-skills`.

> **`computer-use` is a reserved skill name (2.1.332)** on Macs with computer use on: a skill or command of that name stops loading, and a start-up notice says to rename it. No skill here uses the name; do not introduce one.

> **Skills from MCP servers (beta, 2.1.332)** show as `server:skill` in the `/` menu, and other skills keep their names. An MCP server name therefore occupies the same `prefix:` position as a plugin namespace (`skill-naming.md`); a server named after a plugin here would make `/<plugin>:<skill>` ambiguous to a reader.

> **Unsafe names are not offered (2.1.299).** A skill or command whose file or folder name contains hidden, direction-changing or blank-like characters, `<` or `>` is not offered until renamed, and such a `name:` is ignored. The same applies to plugin skill and command paths. Keep names to lowercase letters, digits and hyphens (Naming Conventions below).

> **Wrong-prefix invocation (2.1.299).** The Skill tool's "Unknown skill" error suggests the listed name when `anthropic-skills:` was added by mistake (see the reserved-namespace note above).

> **Plugin load failures (2.1.283).** When a skill's plugin failed to load, the Skill tool says so. Before 2.1.283 it reported the skill as not installed, which pointed at the wrong fix.

### Root-Level `SKILL.md` Layout (2.1.142+)

A plugin with a root-level `SKILL.md` and **no** `skills/` subdirectory is surfaced as a single skill. The plugin itself **is** the skill — useful for tiny single-purpose plugins where the directory overhead is noise:

```
my-singleton-plugin/
├── .claude-plugin/
│   └── plugin.json
├── SKILL.md          # The plugin's one skill
└── README.md
```

Prefer the standard `skills/<skill-name>/SKILL.md` layout when the plugin will grow to multiple skills, or when scripts/assets need to live next to a specific skill. The root-level layout has no advantage once a `skills/` subdirectory exists.

### Required YAML Frontmatter

```yaml
---
name: <Skill Name>        # Optional: uses directory name if omitted
description: <1-2 sentence description of capability>
allowed-tools: <Comma-separated list of tools>
created: YYYY-MM-DD
modified: YYYY-MM-DD
reviewed: YYYY-MM-DD
---
```

> **Note**: `name` is optional — if omitted, the directory name is used. `description` is strongly recommended so Claude knows when to load the skill.

### Optional Frontmatter Fields

```yaml
---
# ... required fields above ...
language: <python|typescript|go|rust|etc>  # Specify primary language (optional)
agent: <agent-name>                         # Specify custom agent to execute skill (optional)
disallowed-tools: <Comma-separated list>    # Remove tools while skill is active (optional, 2.1.152+)
disable-model-invocation: true              # User-only: Claude cannot invoke the skill (optional)
background: false                            # Keep the skill in the conversation (optional)
effort: low                                  # Override session effort while skill is active (optional): low|medium|high|xhigh|max, default inherits
when_to_use: <short trigger guidance>        # Optional: additional triggering guidance beyond description
paths:                                       # Optional: glob-scoped auto-activation
  - "**/some/path/**"
hooks:                                       # Skill-scoped hooks (optional)
  PreToolUse:
    - matcher: "Bash"
      hooks:
        - type: command
          command: 'bash "${CLAUDE_PLUGIN_ROOT}/hooks/validate.sh"'
          timeout: 10
---
```

- **`language`**: Specify the primary programming language for the skill. Helps Claude Code select appropriate models/tools.
- **`agent`**: Specify a custom agent for executing this skill. Overrides default model selection.
- **`disallowed-tools`** (2.1.152+): Comma-separated list of tools to remove from the model while this skill is active. Complements `allowed-tools` (which grants tools) by subtracting tools — useful for keeping a focused skill from reaching for capabilities it shouldn't use. Also supported on slash commands.
- **`disable-model-invocation`**: When `true`, the skill is reserved for the user: its description leaves Claude's context, and the model cannot invoke it through the Skill tool. It also keeps the skill from being preloaded into subagents. Use it for workflows with side effects whose timing the user should control. It says nothing about how the body is processed once the user runs `/name` (`scripts/check-delegation-reachability.sh` guards prose that tells it to). A `/name` the **user** types mid-message is announced to Claude as a skill even when gated (2.1.287); before 2.1.292, a compaction summary repeating `/name` let Claude invoke a gated skill.
- **`effort`**: Overrides the session effort level (`low|medium|high|xhigh|max`) while this skill is active; default inherits the session. Before 2.1.295, a skill's `allowed-tools` and `effort` were dropped when the Skill tool finished before the response stream ended, which denied the skill's Bash commands in `-p` runs — intermittent CI denials on older clients can have this cause. Set it `low` only on genuinely mechanical wrappers — see Model Selection below.
- **`background`**: `false` keeps the skill in the conversation. For a `context: fork` skill that means waiting for the result (`skill-fork-context.md`). Since 2.1.337 Desktop, cloud and Remote Control sessions also offer "Run in background" for any running skill, except on third-party providers, and `false` turns that off. Set it on a skill whose next step needs the user or the skill's own output.
- **`when_to_use`**: Additional triggering guidance beyond `description`, for a skill whose activation conditions need more than one or two sentences to disambiguate from siblings.
- **`paths`**: Glob-scoped auto-activation — the skill's guidance is treated as relevant only when a matching file is in scope (see `.claude/rules/context-engineering.md`). Keep brace groups (`{a,b,c}`) modest — a `paths:` value with many brace groups could OOM-kill or stall the CLI at startup before 2.1.217 added a budget bound; the bound caps the blast radius today, but an enormous glob is still wasted startup cost.
- **`hooks`**: Define hooks that are only active when this skill is loaded. Uses the same schema as settings.json hooks. Agent `Stop` hooks are converted to `SubagentStop` when the agent runs as a subagent. The skills of one source (a repo, the user's folder or a plugin) share a cap of 1,024 hooks and 16,384 matcher characters per session (2.1.304; `hooks-reference.md`). When policy allows hooks from plugins only, a main-conversation skill whose hooks are kept out also loses its `allowed-tools` (2.1.304).

> **Note**: The `description` field must be a string type. Multi-line YAML strings using `|` or `>` are supported. Non-string values cause a crash (fixed in 2.1.51).

> **Malformed frontmatter (2.1.186+)**: Invalid YAML in the frontmatter block no longer fails the skill silently — the body loads with empty metadata (so `description`, `name`, etc. are all unset) rather than the skill disappearing outright.

### String Substitutions

Skills support these dynamic variables in content:

| Variable | Description |
|----------|-------------|
| `$ARGUMENTS` | All arguments passed at invocation; appended as `ARGUMENTS: <value>` if not in content |
| `$ARGUMENTS[N]` | 0-based indexed argument (e.g., `$ARGUMENTS[0]` for first arg) |
| `$N` | Shorthand for `$ARGUMENTS[N]`, one digit only since 2.1.347 (`$0` first, `$1` second); write `$ARGUMENTS[10]` for later ones |
| `${CLAUDE_SESSION_ID}` | Current session ID — useful for logging and session-specific files |
| `${CLAUDE_SKILL_DIR}` | Directory containing the skill's `SKILL.md` file — use for bundled scripts |
| `${CLAUDE_EFFORT}` | Current effort level (`low`, `medium`, `high`, `xhigh`, `max`). Before 2.1.284 ultracode forced `xhigh` and reported as it; since then ultracode is a separate toggle that stays on at any effort level, so presumably this variable no longer reveals it (inferred from the changelog, not tested) — use for effort-aware behavior |
| `${CLAUDE_PLUGIN_ROOT}` | Root of the loaded plugin (hooks only) |

> **Unmatched positionals render verbatim (2.1.210+)**: An unmatched `$1`/`$2`… placeholder (no argument supplied at that position) renders literally rather than being silently stripped — a skill body written assuming missing positionals vanish will instead show a literal `$2` in output.

> **Argument values are not re-expanded (2.1.233+)**: An argument's *value* is no longer re-expanded as a further substitution marker — if a caller passes the literal text `$1` as one argument, it is not substituted a second time.

**Examples:**

```markdown
## Execution

Fix GitHub issue $ARGUMENTS.

Migrate the $ARGUMENTS[0] component from $ARGUMENTS[1] to $ARGUMENTS[2].

Log to logs/${CLAUDE_SESSION_ID}.log.

Run helper: !`bash ${CLAUDE_SKILL_DIR}/scripts/helper.sh`
```

Since 2.1.332 a `PreSkillShellCommand` hook can refuse a skill's or command's inline `!` shell lines as the skill loads (`hooks-reference.md`, and the detail in `docs/hooks-version-history.md`). A skill whose body depends on load-time `!` output must read sensibly when that output is missing: say what the command would have shown and how to get it, rather than reasoning over an empty slot.

Since 2.1.290, a `!` shell command containing raw control characters other than tab and newline is refused, with a message showing where they are.

Since 2.1.301, substitution fills only the first 64 argument names, each up to 64 characters; a skill with more or longer names stalled before. Keep `args:` well inside both. Since 2.1.299, `UserPromptSubmit` hooks run before a skill expands, so they gate its `!` shell lines (detail and the frontmatter-hook caveat: `hooks-reference.md`). A `!` line no longer runs twice when a newer message interrupts it (2.1.299).

> **Escaping a literal `$` (2.1.163+)**: a `$` immediately before a digit is treated as a positional substitution (`$0`, `$1`, …). To emit a **literal** `$` before a digit in a skill/command body, escape it as `\$` — e.g. write `\$5.00` to render `$5.00` instead of substituting argument 5. Only `$` followed by a digit needs escaping; a `$` before a letter or space is left alone.
>
> Since 2.1.347 a price such as `$20` stays as written, and so does a `$N` right after one or two capitals (`ID$1`): write `ID$ARGUMENTS[1]` to substitute there. `$N` is one digit there, so a one-digit price such as `$5.00` still needs the `\$` escape, and older clients need it for every price.

Since 2.1.334 `${user_config.KEY}` in a plugin skill or agent falls back to the option's declared default.

### Loading Fixes (2.1.334–2.1.339)

- Nested braces in a rule's or skill's `paths:` (`src/{a,b/{c,d}}/*.ts`) expand correctly (2.1.334). Before, some of the named files never matched, so write separate globs if older clients matter. No `paths:` in this repo nests braces.
- A skill with `disable-model-invocation: true` is no longer refused when the user asks for it in a message sent while Claude works (2.1.336).
- Several Skill calls in one reply no longer re-send the agent list and MCP instructions each time (2.1.334). MCP-server skills (beta) no longer disappear when the server rate-limits a second start-up request (2.1.337).
- `CLAUDE.md` `@`-imports of Markdown files load when a comma or period follows (2.1.339).

### Loading and Headless Changes (2.1.340–2.1.353)

- **`!` lines with arguments in headless runs (2.1.348):** in `claude -p` and piped runs, a `!` line that uses piped arguments beyond one plain word is not run; it is left for Claude to run. A skill that must work headless passes arguments in the prompt text and lets a normal Bash call use them.
- **Exit code (2.1.346):** `claude -p` exits 1 when a skill cannot build its prompt, for example because its `!` line failed.
- Frontmatter over 64 KB stops a project or plugin skill, command or agent from loading; `/status` names the file (2.1.340).
- `disableSkillShellExecution` in user settings wins over a project's `.claude/settings.json`, not over `settings.local.json` (2.1.353). A `!` line may therefore never run; the body must still make sense.
- Skills and agents load from trusted `permissions.additionalDirectories` in `settings.local.json` (2.1.349). Picking a built-in such as `/login` in the `/` menu no longer runs a skill of the same name (2.1.346).

### Model Selection

Skills inherit the user's active model by default. Tag a skill with `model:` only at the **extremes** where the case for overriding inheritance is clear:

| Tag | Use for | Examples |
|-----|---------|----------|
| `model: opus` | Deep reasoning, multi-file orchestration, security review, architecture, long agentic chains | Skills that spawn many subagents, security audits, complex refactors, ADR/PRD synthesis |
| `model: sonnet` + `effort:` | Bounded, checkable work: the done check fits in one sentence and a wrong answer is cheap to catch | CLI tool wrappers (fd, rg, jq), formatters, status checks, single-file lookups |
| `model: haiku` + `effort: low` | A **report, listing, or user-driven terminal task** whose output ends the turn, with no `AskUserQuestion` | Script-backed status rollups, read-only listings, one-command wrappers the user types |
| _(unset)_ | Everything in the middle | Default — inherits the user's active model |

**Scope of a skill's `model:` (2.1.330):** a skill Claude runs with a `model` setting, other than a `context: fork` skill, now leaves subagents, forks, compaction and `/recap` on the session's model; only the skill's own turn uses the override. A skill that needs its spawned agents on a given model must say so per spawn (`Agent(model: …)`) or in the agent's frontmatter.

`model:` also accepts `fable` and `inherit` (Claude Code 2.1.255+). `inherit` is identical to leaving the field unset; `fable` is a turn-scoped override worth tagging only on a skill whose work is genuinely long-horizon or verification-heavy — otherwise the session model decides.

**Why both extremes?** A user defaulting to Opus saves cost when a *genuinely* mechanical skill self-selects Sonnet. A user defaulting to Sonnet (or Haiku) gets reliable results when a complex skill self-selects Opus.

**`model: sonnet` is a real option on 5.5, not a narrow exception.** The earlier advice to prefer Opus at low effort over Sonnet rested on Opus 4.8 beating Sonnet 4.6 at high effort on quality and tokens. `opus`/`sonnet` now resolve to Opus 5.5 (2.1.280, $4/$20 per MTok) / Sonnet 5.5 (on the Anthropic API since 2.1.284, $2/$10), that result was never re-measured, and effort names do not map across generations. Tag `model: sonnet` with an explicit `effort:` on a skill whose work is bounded and checkable: the done check fits in one sentence and a wrong answer is cheap to catch. `effort` remains a cost lever within either model. #3116 calibrates the boundary with the cross-model delta harness in [`.claude/rules/skill-evaluation.md`](skill-evaluation.md); confirm per skill there when the call is close. The subagent tiers are in `agent-development.md` § Model Selection for Agents.

**Hard constraints:**

- **`model: haiku` only within its two limits.** The alias resolves to Haiku 5.5 since Claude Code 2.1.293, which supports `effort` and is an auto-mode model. The 2026-10 re-evaluation (`docs/audits/haiku-5.5-reevaluation-2026-10-10.md`) found two hazards, both enforced by `check_skill_frontmatter()`, which also requires an explicit `effort` beside `model: haiku` (Haiku 5.5 defaults to `medium`):
  - **No `AskUserQuestion`.** Haiku 4.5 skills got empty prompts back (#881), and that has not been re-measured on 5.5.
  - **No `user-invocable: false` without `context: fork`.** The override "applies for the rest of the current turn", so a skill only the model loads hands the work that loaded it to Haiku: an implementation after `git-branch-naming`, a fix loop after a test run. With `context: fork` the value sets only the fork's model. The lint cannot see the softer version of this: a user-invocable skill the model also calls mid-task (`code-lint` in a fix loop, `bun-add` before implementing). Judge that in review, and leave `model:` unset when the skill is a step inside larger work.
- **A skill pin bills Haiku at its higher tier.** Haiku's $0.10/$0.50 rate applies to prompts up to 100k tokens. A skill's `model:` runs the main session, which carries the same CLAUDE.md and rules chain (~72k), skill listing (~33k) and tool and MCP schemas that put a default subagent at a measured 124,068 tokens (`docs/audits/haiku-5.5-reevaluation-2026-10-10.md`), so a pinned skill bills at $0.50/$2.50. That is about a quarter of Sonnet's price ($2/$10 for Sonnet 5.5, which the `sonnet` alias resolves to on the Anthropic API since 2.1.284), not a twentieth. Delegated work can get the low tier: a lean subagent (`omitClaudeMd: true` + a narrow `tools:` list) starts at about 3k. See `agent-development.md` § Lean subagents.
- **Do NOT tag the middle.** If you can't articulate why the skill needs Opus or why its work is bounded enough for Sonnet, leave `model:` unset and let inheritance decide.
- The `model:` field is also supported in agent definitions (see `.claude/rules/agent-development.md`).

### Date Fields

| Field | Purpose | When to Update |
|-------|---------|----------------|
| `created` | Initial creation date | Set once at creation |
| `modified` | Last substantive change | Content updates (not typo fixes) |
| `reviewed` | Last verified current | After checking against latest docs |

**Review triggers**: Tool major version releases, Claude Code updates, quarterly audits.

`/doctor prompt-audit` (also `/checkup prompt-audit`, 2.1.283) audits CLAUDE.md, skills, agents and commands for older-model prompting patterns, and lists stale paths/commands and contradicting instruction files first. It is an optional input to a review pass (`docs/audits/README.md`).

### Common Tool Sets

| Skill Type | Typical Tools |
|------------|---------------|
| CLI tool | `Bash(<tool> *), Read, Grep, Glob` |
| Development | `Bash(<command> *), Read, Write, Edit, Grep, Glob` |
| Research | `Read, WebFetch, WebSearch, Grep, Glob` |

Task tools (`TodoWrite`, `TaskCreate`/`TaskUpdate`/`TaskList`): see `.claude/rules/agentic-permissions.md` § Standard Permission Sets for availability and grant guidance.

`Bash(<tool> *)` stands for one narrow pattern per command the skill runs, never a bare `Bash`; `.claude/rules/agentic-permissions.md` § Skill `allowed-tools` is a pre-approval, so the standard is narrow patterns owns that standard.

### Permission Patterns

A skill's `allowed-tools` pre-approves the listed tools for the turn that invokes it, so list narrow `Bash(<command> *)` patterns, never a bare `Bash`. `.claude/rules/agentic-permissions.md` owns the grant model (§ Skill `allowed-tools` is a pre-approval, so the standard is narrow patterns) and the `Skill(<name> *)` prefix syntax (§ Pattern Examples); `.claude/rules/auto-mode.md` owns which `settings.json` rules auto mode drops.

As of 2.1.147, auto mode no longer suppresses `AskUserQuestion` when a user or skill explicitly relies on it — a skill built around an `AskUserQuestion` prompt keeps working under auto mode.

Under managed `allowManagedPermissionRulesOnly`, a repo, user or `--add-dir` skill's `allowed-tools` no longer pre-approves its own tools (2.1.282); only managed rules grant. A skill that relies on `allowed-tools` will prompt in such an org. Since 2.1.284 the same holds for plugins from marketplaces, claude.ai and npm; only plugins from an official Anthropic source, or a source managed settings vouch for, keep the pre-approval. Before 2.1.292, a skill's `allowed-tools` rule could come back in a later turn after leaving auto or plan mode mid-turn.

See `.claude/rules/agentic-permissions.md` for canonical patterns and `.claude/rules/auto-mode.md` for the full auto-mode model.

## Content Structure

Follow this structure for consistency:

```markdown
# <Skill Name>

## Core Expertise
- Why this tool matters
- Key advantages over alternatives
- Performance characteristics

## Essential Commands
- Most common operations with examples
- Group by workflow (install, run, test, build)

## Advanced Features
- Lesser-known but useful flags
- Complex patterns

## Common Patterns
- Real-world usage examples
- Integration with other tools

## Agentic Optimizations (optional; keep where the commands are the payload)
| Context | Command |
|---------|---------|
- Table of optimized commands for AI workflows

## Quick Reference
| Flag | Description |
|------|-------------|
- Compact reference table of key flags

## Error Handling (optional)
- Common issues and solutions
```

## Naming Conventions

| Pattern | Example |
|---------|---------|
| Tool-focused | `fd-file-finding`, `rg-code-search` |
| Workflow-focused | `bun-development`, `bun-package-manager` |
| Framework-focused | `biome-tooling`, `typescript-strict` |

A skill is found by the `name` in its SKILL.md even when the folder name differs, and the listing shows both (2.1.290). A `name` over 256 characters is ignored (2.1.292). Before 2.1.312 one command with an invalid name stopped every command from loading, and `claude -p` could end with no output; on older clients, an invalid name anywhere in the loaded set looks like a global outage.

Do not name a skill `verify` unless it is meant to gate commits: since 2.1.286, when project or user skills include one named `verify`, Claude is told to run it right before committing, except for docs-only and tests-only commits. No skill in this marketplace is named `verify`.

## Skill Granularity

Choose granularity based on:

| Factor | Single Skill | Multiple Skills |
|--------|--------------|-----------------|
| Related operations | Yes | No |
| Shared context | Yes | No |
| Independent workflows | No | Yes |
| Different user intents | No | Yes |

**Rule of thumb**: If operations are typically used together, keep them in one skill.

## User-Invocable Skills

Skills that accept arguments use the same frontmatter as other skills, with additional fields:

```yaml
---
name: <skill-name>
description: <What it does, with trigger phrases>
args: <argument specification>
allowed-tools: <Comma-separated list>
argument-hint: <Human-readable hint>
created: YYYY-MM-DD
modified: YYYY-MM-DD
reviewed: YYYY-MM-DD
language: <optional-language>     # Specify primary language (optional)
agent: <optional-agent>           # Specify custom agent (optional)
---
```

User-invocable skills typically follow this content structure:

```markdown
# /<skill-name>

<Brief description>

## Context
- Environment detection commands (backticks for execution)

## Parameters
- Detailed parameter descriptions

## Execution
- Command templates with conditional logic

## Post-actions
- Follow-up steps after execution
```

## Plugin Metadata

Update `.claude-plugin/plugin.json` when adding skills:
- Add relevant keywords
- Update description if scope changes

Update `README.md`:
- Add skill to skills table
- Add usage examples for new commands

## Related Rules

For creating agents (rather than skills), see `.claude/rules/agent-development.md`.

## Git Workflow

All commits and PR titles **must** follow conventional commit format. See `.claude/rules/conventional-commits.md` for the full standard.

Use the plugin name as the scope:

```bash
git commit -m "feat(git-plugin): add commit workflow skill"
git commit -m "fix(configure-plugin): correct frontmatter extraction"
git commit -m "docs(blueprint-plugin): update skill README"
```

| Type | When to Use |
|------|-------------|
| `feat` | New skill or meaningful new capability |
| `fix` | Correcting broken skill behaviour |
| `docs` | README, CHANGELOG, or inline documentation only |
| `refactor` | Restructuring a skill without behaviour change |
| `chore` | Metadata updates (plugin.json, marketplace.json) |

PR titles must also follow this format — they become the squash-merge commit message that drives release-please version bumps.


