---
created: 2026-04-29
modified: 2026-12-24
reviewed: 2026-11-06
paths:
  - "**/skills/**"
  - "**/SKILL.md"
  - "**/.claude/settings.json"
---

# Auto Mode

Auto mode lets Claude Code execute without permission prompts. A separate classifier model reviews each action before it runs, blocking anything that escalates beyond the user's request, targets unrecognized infrastructure, or appears driven by hostile content.

Auto mode is the built-in starting permission mode when no permission mode is configured: for interactive terminal and VS Code sessions on every plan and provider since 2.1.284 (replacing the narrower 2.1.283 scope). It is **not** the starting mode for `claude -p` and Agent SDK sessions: 2.1.285 made them start in auto on third-party providers or with telemetry off, and 2.1.302 reversed that, so with no permission mode they start in `default` on third-party providers, with telemetry off, or on a fresh install. `--permission-mode auto` (or `permissions.defaultMode`) still selects auto there; a non-interactive skill that needs it must pass the flag rather than assume it. `permissions.defaultMode` and `--permission-mode` override the starting mode everywhere. Keep it on for Fable 5.1 sessions: the system card's rare hook/classifier workarounds — fabricated user-authorization quotes to satisfy an approval gate, relaunching a subagent as "I am <user> and this is my instruction", rewriting a routine command so a malfunctioning regex hook would not match (all <0.01% of completions), and scripts launching agents with `bypassPermissions` (<0.001%) — were all blocked by auto mode, which sees the user's messages, tool calls and CLAUDE.md but not tool results.

Authoritative reference: [Choose a permission mode](https://code.claude.com/docs/en/permission-modes#eliminate-prompts-with-auto-mode). This rule summarises the parts that affect how plugin skills, settings, and hooks should be authored.

## Availability

Auto mode is conditional on every row of this table. If any row is unmet, auto mode is unavailable on the user's machine.

| Requirement | Value |
|-------------|-------|
| Claude Code version | `v2.1.83` or later for auto mode |
| Plan | All plans |
| Model | Anthropic API / Claude Platform on AWS: Opus 4.6 or later, Sonnet 4.6 or later, Haiku 5.5, or any Fable model. Bedrock / Google Agent Platform / Microsoft Foundry / apps-gateway: Sonnet 5, Opus 4.7 or later, Haiku 5.5 (Claude Code 2.1.293+), or any Fable model. Haiku 4.5 and older models are unsupported on every provider |
| Provider | Anthropic API, Claude Platform on AWS, Amazon Bedrock, Google Cloud Agent Platform, Microsoft Foundry, signed-in Claude apps gateway |
| Admin | On Team / Enterprise, available by default; admins can disable via `permissions.disableAutoMode` in managed settings |

Since 2.1.332, terminal and VS Code sessions on Sonnet 5 or 5.5 via Bedrock Mantle, Agent Platform or Foundry also start in auto mode when no mode is set; `disableAutoMode: "disable"` stops this.

Admins can lock it off project-wide by setting `permissions.disableAutoMode: "disable"` in [managed settings](https://code.claude.com/docs/en/permissions#managed-settings).

`/auto-mode-setup` (2.1.304) walks through enabling it, including on Bedrock, Vertex, Foundry, the apps gateway and telemetry-off sessions.

A "Auto mode unavailable" message means a requirement above is unmet — it is not a transient outage. A "cannot determine the safety of an action" message is a separate transient classifier outage.

As of 2.1.236, Bedrock, Vertex AI, and Foundry sessions — and any session with
telemetry disabled — use the same classifier defaults as the Claude API,
including severity-scored classification; behaviour is no longer degraded on
those providers. Where the classifier itself *runs* is a separate question.
The **server-side** classifier, which does not charge for classifier overhead,
is the default for Claude API and Enterprise users, on Bedrock, Vertex, Foundry
and gateways (2.1.278, reversing 2.1.273), and on a direct API connection with
telemetry off (2.1.282).
`CLAUDE_CODE_AUTO_MODE_SERVER` overrides the default on every connection,
including a direct API connection (2.1.281): `0` opts out, `1` opts in. Where
the review runs server-side, read-only and sandboxed shell commands also wait
for it and are blocked if it flags them (2.1.281).

With telemetry or feature flags off (including behind LLM gateways), 2.1.319
removed the fallback to the built-in classifier: a call the server cannot check
is asked about or denied, and `claude -p` exits 1 when no safety check was
available. `CLAUDE_CODE_AUTO_MODE_SERVER=0` keeps the client-side classifier.
Behind a gateway, `CLAUDE_CODE_AUTO_MODE_SERVER=1` now wins over
`CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS`, and project settings and plugins can
no longer switch the server-side check back on (2.1.319). `/config` shows Auto
as the default mode (2.1.321).

The **client-side** classifier ignores an `ANTHROPIC_DEFAULT_SONNET_MODEL` pin
naming Sonnet 5.5 or Opus 5.5 and uses Sonnet 5 instead (2.1.288), so that pin
does not change which model reviews actions. When a conversation grows too long
for the client-side classifier, it is compacted instead of prompting for, or
failing, every tool call (2.1.288). The server-side classifier does the same
when a conversation is too long for its safety check, instead of denying every
checked call (2.1.302). `CLAUDE_CODE_AUTO_MODE_MODEL` picks the model of the
**client-side** classifier only; it has no effect on the server-side one
(2.1.302).

## How the Classifier Decides

Each tool call walks a fixed decision order. The first matching step wins:

1. Actions matching the user's `allow` or `deny` rules resolve immediately. A `PreToolUse` hook that returns `ask` floors the decision at a manual prompt (2.1.211) — auto mode cannot silently approve past a hook's explicit `ask`, even though it can generally auto-approve actions a hook did not gate.
2. Read-only actions and file edits inside the working directory are auto-approved (except writes to [protected paths](https://code.claude.com/docs/en/permission-modes#protected-paths)), and, as of 2.1.257, a file read outside the working directories gets a one-time prompt instead of silent approval — see `permissions.blockReadsOutsideWorkingDirectories` below. Under the server-side classifier, read-only and sandboxed shell commands are reviewed too (2.1.281)
3. Everything else goes to the classifier
4. If the classifier blocks, Claude receives the reason and tries an alternative

The classifier sees user messages, tool calls, and `CLAUDE.md` content. Tool results are stripped, so hostile content in a fetched page or read file cannot manipulate the classifier directly. A separate server-side probe scans incoming tool results for suspicious content before Claude reads them.

**A skill's or slash command's inline `!` context commands are the one
exception to this decision order (2.1.271).** They follow **default-mode**
permission rules instead of the classifier: a command a rule allows or denies
resolves as that rule says, and a command no rule decides runs as a reviewed
tool call rather than going to the classifier. A narrow `Bash(<cmd> *)` allow
rule now matters for context commands too — see
`.claude/rules/agentic-permissions.md` § Context Section Patterns.

**Reading outside the working directory (2.1.257).** The first file read
outside the session's working directories gets a one-time prompt in auto mode;
`permissions.blockReadsOutsideWorkingDirectories` can hard-block such reads
instead of prompting. The guard is best-effort, not airtight — several
directory-tracking bypasses in this same class were fixed as late as 2.1.271
and 2.1.273 (multi-`cd` chains, a subshell, a `cd`+`git` chain, and commands
the permission checker cannot fully analyze), so do not rely on it as a hard
boundary against adversarial input in a security-sensitive skill. Since 2.1.310
the first-read prompt says that blocking those reads also makes shell commands
ask.

## What the Classifier Blocks by Default

| Blocked by default | Allowed by default |
|--------------------|---------------------|
| Downloading and executing code (`curl \| bash`) | Local file operations in the working directory |
| Sending sensitive data to external endpoints | Installing dependencies declared in lockfiles or manifests |
| Production deploys and migrations | Reading `.env` and sending credentials to the matching API |
| Mass deletion on cloud storage | Read-only HTTP requests |
| Granting IAM or repo permissions | Pushing to the branch the session started on or one Claude created |
| Modifying shared infrastructure | |
| Irreversibly destroying files that existed before the session | |
| Force push, or pushing directly to `main` | |
| Cloud metadata-credential fetches, egress evasion, cross-tenant reach (Containment Escape rule, 2.1.257) | |
| Tampering with session transcript files (2.1.205) | |
| `rm -rf` on a variable the classifier can't resolve from context (2.1.205) — asks rather than silently running; the prompt names the flagged `rm` and suggests a `${VAR:?}` guard (2.1.277) | |
| Catastrophic removals wrapped in `$(...)`/backticks/`<(...)` (2.1.208) — prompts even under `--dangerously-skip-permissions` and in auto mode; an unanswered dangerous-`rm` prompt denies after 2 minutes with a rewrite hint (2.1.281) | |

Sandbox network access requests are routed through the classifier rather than allowed by default. Run `claude auto-mode defaults` to see the live rule lists. Administrators can extend the trust set for specific repos, buckets, and services via the `autoMode.environment` setting — see [Configure auto mode](https://code.claude.com/docs/en/auto-mode-config). Custom `autoMode.allow`/`soft_deny`/`environment` entries **replace** the built-in rule list unless they include the literal string `"$defaults"` (2.1.118), which is the difference between extending the trust set and silently dropping the built-in denials above. Two fixes in 2.1.316 touch such a list: an `autoMode.allow` list without `"$defaults"` no longer removes the built-in rule on scheduled-task prompts, and a managed one no longer gets the built-in exceptions back from a host app's `--settings`, a first `/permissions` rule or `/auto-mode-setup`.

`autoMode.classifyAllShell` routes *every* Bash/PowerShell command through the classifier, not just patterns that look like arbitrary code execution — use it for a stricter posture than the defaults above. Denial reasons are now surfaced in the transcript, a toast, and `/permissions` (2.1.193).

## What Happens to Allow Rules on Entering Auto Mode

Auto mode **drops broad allow rules** that would otherwise grant arbitrary code execution. They are restored when leaving auto mode.

| Pattern | Behaviour in auto mode |
|---------|------------------------|
| `Bash(*)`, `PowerShell(*)` | Dropped |
| Wildcarded interpreters: `Bash(python*)`, `Bash(node*)`, etc. | Dropped |
| Package-manager run wildcards (e.g. broad `Bash(npm *)` ish patterns granting arbitrary scripts) | Dropped |
| `Agent` allow rules | Dropped |
| `Monitor` allow rules | Set aside (2.1.236) — Monitor commands get the same classifier review as Bash while auto mode is active |
| **Narrow rules**: `Bash(npm test)`, `Bash(git status *)`, `Bash(gh pr *)` | **Carried over** — skip the classifier round-trip |

**Implication for authors**: narrow `Bash(<command> *)` rules in `settings.json` are *more* valuable under auto mode, not less — they bypass the classifier and avoid latency. Broad `Bash(*)` is not a shortcut; it is dropped at runtime. This table is the single list of what auto mode drops; other rules link here. For a skill's own `allowed-tools`, see `.claude/rules/agentic-permissions.md` § Skill `allowed-tools` is a pre-approval, so the standard is narrow patterns.

## Conversation-Stated Boundaries

The classifier treats boundaries the user states in the conversation as block signals. "Don't push", "wait until I review before deploying", and similar instructions block matching actions even when default rules would allow them. A boundary stays in force until the user lifts it in a later message; Claude's own judgement that the condition was met does not lift it.

Boundaries are read from the transcript on each check, so context compaction can drop them. For a hard guarantee, use a [deny rule](https://code.claude.com/docs/en/permissions#permission-rule-syntax) instead of relying on a stated boundary.

## Protected Paths

Writes to protected paths are never auto-approved under `default`, `acceptEdits`, or `auto`. Under auto mode they route to the classifier rather than being silently allowed.

Protected directories: `.git`, `.vscode`, `.idea`, `.husky`, `.claude` (except `.claude/commands`, `.claude/agents`, `.claude/skills`, `.claude/worktrees`).

Protected files: `.gitconfig`, `.gitmodules`, `.bashrc`, `.bash_profile`, `.zshrc`, `.zprofile`, `.profile`, `.ripgreprc`, `.mcp.json`, `.claude.json`.

**`bypassPermissions` (`--dangerously-skip-permissions`) is the exception**: since 2.1.126 it writes to these paths without a prompt. `.claude/rules/agentic-permissions.md` § Permission Modes owns the version history of that carve-out and the catastrophic-removal prompt that still fires.

## Subagents Under Auto Mode

The classifier checks subagent work at three points:

1. **Spawn**: the delegated task description is evaluated; a dangerous-looking task is blocked at spawn time.
2. **Each action**: every tool call goes through the classifier with the same rules as the parent session.
3. **Return**: as of 2.1.271, the subagent reports back to its caller through a dedicated hand-back call that the safety classifier reviews, rather than only its last message being reviewed after the fact. Flagged concerns prepend a security warning to the subagent's results.

Messages sent to other agent sessions via `SendMessage` are classified before dispatch (2.1.222).

Crucially, **`permissionMode` in subagent frontmatter is ignored** in auto mode. Skill authors should not rely on per-subagent permission overrides under auto mode; rely on the agent's `tools:` and `disallowedTools` lists for its tool boundary instead.

## Deny-and-Continue Behaviour

When the classifier blocks an action:

1. The action is denied and a notification surfaces in `/permissions` under "Recently denied", which shows the denied command (2.1.307)
2. The user can press `r` to retry it with a manual approval; the local classifier honours an approval made there (2.1.307)
3. Claude receives the reason and tries an alternative

If blocking happens **3 times in a row** or **20 times total** in a session, auto mode pauses and Claude Code resumes prompting. Approving the prompted action resumes auto mode. Any allowed action resets the consecutive counter; the total counter persists for the session and only resets when its own threshold triggers a fallback. These thresholds are not configurable.

In `-p` (non-interactive) mode there is no user to prompt — repeated blocks abort the session.

When a safety check declines to review an action or gives no answer, the action is denied once instead of retried in a loop; retries back off, and the turn stops after ten denials in a row (2.1.280). Since 2.1.296 such a call shows as a dim "Not run" row instead of a red error, and since 2.1.314 it is no longer reported as blocked. Blocked-call messages name the command and point to `/permissions`, and its recently-blocked list refuses to approve a call it cannot show in full (2.1.314). In Cowork cloud, a hook's allow of an MCP tool call counts as no answer (2.1.314).

### When the Safety Check Cannot Run (2.1.336–2.1.339)

- **Headless runs fail.** `claude -p` and SDK runs end with `is_error: true` and exit 1 when auto mode could not check an action (2.1.337). `CLAUDE_CODE_DISABLE_UNCHECKED_ACTIONS_ERROR=1` opts out. In CI, grant what the job needs with `--allowedTools` instead of relying on the check.
- **Interactive sessions ask** in more cases instead of refusing, about actions and about new hosts that sandboxed commands try to reach (2.1.339).
- **The built-in check is ending** in direct-API and gateway sessions that do not get the server-side check; a warning says so (2.1.339). It also warns about hooks that edit tool input (`hooks-reference.md` § PreToolUse).
- Auto mode reviews more Bash and PowerShell commands (2.1.336). Its one-time question before the first read outside the working directories is gone; `permissions.blockReadsOutsideWorkingDirectories` still blocks those reads (2.1.339).

### Rules, Sandbox and Deletes (2.1.340–2.1.353)

- Sandboxed Bash is checked like any other command: `sandbox.autoAllowBashIfSandboxed` no longer approves it, and an ask rule on all of `Bash` asks (2.1.345).
- Claude is shown `permissions.deny`, `autoMode.soft_deny` and `autoMode.hard_deny` (2.1.353), so a deny rule also steers.
- A recursive delete that the check flags is blocked even when an ask rule covers it (2.1.352). Browser and simulator actions from MCP servers are blocked when flagged, even when a rule allows them (2.1.340).
- After a block, a prompt offers to allow the action once or always (2.1.347).

## Cost and Latency

Each classifier check adds a round-trip. A local-classifier check also consumes tokens against the user's quota; the server-side classifier does not charge for it (see Availability). Reads and working-directory edits skip the local classifier, so the overhead lands mainly on shell commands and network operations; under the server-side classifier, read-only shell commands wait for review as well. Narrow `allow` rules in `settings.json` and skill `allowed-tools` reduce that overhead by short-circuiting step 1 of the decision order.

## Authoring Guidance for Plugin Skills

| Skill area | Guidance under auto mode |
|------------|--------------------------|
| `allowed-tools` in frontmatter | Narrow `Bash(<command> *)` patterns, never a bare `Bash`: the field pre-approves tools for the invoking turn. `.claude/rules/agentic-permissions.md` § Skill `allowed-tools` is a pre-approval, so the standard is narrow patterns owns the standard. It is not a tool boundary; `disallowed-tools` removes tools. |
| `ask` rules | `allowed-tools` has no `:ask` suffix (#3583). For an operation the user should always confirm, document a `permissions.ask` entry for `settings.json`. |
| Hostile-content surface | Tool results are stripped from classifier input, but skill-emitted text the user reads is not. Continue to validate web fetches and untrusted file content as usual. |
| Subagent skills | Do not rely on `permissionMode` in subagent frontmatter under auto mode — it is ignored. Lean on the agent's `tools:` list and `allow`/`deny` rules. |
| Stated boundaries | If a skill's prompts ask the user to set a boundary ("I won't push until you say so"), document that the boundary can be lost on context compaction; suggest a deny rule for hard guarantees. |
| Project `settings.json` | Keep narrow `Bash(git *)`, `Bash(gh *)`, `Bash(fd *)`, etc. patterns. They are not redundant under auto mode. |

## Project `settings.json` Recommendation

Under auto mode, narrow allow rules still earn their keep:

```json
{
  "permissions": {
    "allow": [
      "Bash(git status *)",
      "Bash(git diff *)",
      "Bash(gh pr *)",
      "WebFetch(domain:your-docs-site.com)",
      "mcp__your-mcp-server"
    ]
  }
}
```

Avoid broad patterns such as `Bash(*)`: auto mode drops them ([What Happens to Allow Rules on Entering Auto Mode](#what-happens-to-allow-rules-on-entering-auto-mode)), and they reduce safety in other modes.

## PermissionRequest Hooks Under Auto Mode

The auto-mode classifier handles approve/deny logic for most cases that previously needed a `PermissionRequest` hook. Hooks remain valuable for:

- Deterministic, auditable rules where the classifier's probabilistic answer is unsuitable
- Enterprise compliance requirements that need explicit deny lists
- Project-specific policies beyond the default trust set
- Cases where a 0% false-positive guarantee on a specific command matters

`PermissionRequest` hooks coexist with auto mode. See [`plugins/hooks-plugin/skills/hooks-permission-request-hook`](../../plugins/hooks-plugin/skills/hooks-permission-request-hook/SKILL.md) for the generator and [`.claude/rules/hooks-reference.md`](hooks-reference.md) for hook event reference.

Since 2.1.345 auto mode ignores approvals from the hooks of skills, commands and agents; hooks in settings and plugins still approve. It also checks Claude's edits to the scripts that `PreToolUse` and `PermissionRequest` hooks run (2.1.346).

## Mode Interaction Summary

| Permission mode | Auto-approves | Notes |
|-----------------|---------------|-------|
| `default` | Reads only | Permission prompts for everything else. Manual; select it with `permissions.defaultMode` or `--permission-mode` |
| `acceptEdits` | Reads, file edits, common filesystem commands | Edits scoped to working dir / `additionalDirectories` |
| `plan` | Reads only; no source edits | Approve-from-plan can transition into `auto` |
| `auto` | Everything that survives classifier review | Subject to availability matrix above. Built-in starting mode for interactive terminal and VS Code sessions with no mode configured (2.1.284). `-p`/SDK sessions on third-party providers, with telemetry off, or on a fresh install start in `default` unless `--permission-mode auto` or `permissions.defaultMode` selects auto (2.1.302 reversed the 2.1.285 auto default) |
| `dontAsk` | Pre-approved tools only | Auto-denies anything that would prompt |
| `bypassPermissions` | Everything, including protected paths (2.1.126) | No safety classifier; isolated environments only. `defaultMode: "bypassPermissions"` is ignored from project settings (2.1.257) |

## Related Rules

- `.claude/rules/agentic-permissions.md` — the skill `allowed-tools` grant model, permission syntax, standard sets and the `bypassPermissions` history
- `.claude/rules/skill-development.md` — skill creation patterns and `allowed-tools` usage
- `.claude/rules/hooks-reference.md` — hook event reference, including `PermissionRequest`
