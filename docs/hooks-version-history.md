# Hook Behaviour Fixes: Version History

Dated record of hook bugs Claude Code has since fixed. [`.claude/rules/hooks-reference.md`](../.claude/rules/hooks-reference.md) describes current behaviour; this file holds what used to be broken, moved out so the path-scoped rule stays under the 50,000-char ceiling (`scripts/check-context-engineering.py --strict`). Read the table only when debugging a hook on a Claude Code older than the version tagged in it. [Behaviour changes from 2.1.317](#behaviour-changes-from-21317) holds current behaviour that no longer fits in the rule; read it before relying on a hook detail newer than 2.1.316.

| Version | Area | What was broken, and the fix |
|---------|------|------------------------------|
| 2.1.141 | Worktree | Hooks fired after an `EnterWorktree` switch received a `transcript_path` pointing at the pre-switch working directory, breaking transcript-reading helpers. The path now reflects the new worktree. |
| 2.1.147 | `if` matching | Hook `if` conditions that scoped a command shape with arguments, e.g. `PowerShell(git push*)`, never matched; only the bare `PowerShell(*)` form worked. Argument-scoped conditions now match as written. |
| 2.1.163 | `if` matching | `if: "Bash(...)"` fired on **every** Bash command containing `$()` or `$VAR`. The condition now also matches commands inside subshells and backticks, so `if: "Bash(git push*)"` fires for `$(git push ...)` and `` `git push ...` `` without matching unrelated commands that merely contain a `$`. |
| 2.1.176 | `if` matching | Path-scoped conditions for Read/Edit/Write (`Edit(src/**)`, `Read(~/.ssh/**)`, `Read(.env)`) silently failed to fire. They now match. |
| 2.1.191 | Matchers | Comma-separated matchers (`"Bash,PowerShell"`) silently never fired. They now match either tool. |
| 2.1.199 | `SessionStart` | `SessionStart`, `Setup` and `SubagentStart` hooks hid stderr on exit code 2; the error text now shows in the transcript like other command hooks. |
| 2.1.239 | Remote sessions | Remote/web sessions now send keep-alives while a long `SessionStart`/`Setup` hook runs, so the container is no longer idle-reaped mid-hook (relevant to the 300-600s `SessionStart` timeout recommendation). |
| 2.1.239 | Working directory | If the session's working directory is deleted mid-session, hooks no longer fail with `posix_spawn ENOENT`; they run from the project root or the user's home directory. |
| 2.1.72 | Permissions | A `PreToolUse` hook returning `"allow"` could bypass `deny` rules, including managed ones. `deny` rules now always take precedence. |
| 2.1.74, 2.1.268 | `SessionEnd` | `SessionEnd` hooks were hard-capped at 1.5 seconds regardless of `hook.timeout`. 2.1.74 let `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS` raise it for hooks with an explicit per-hook `timeout`; hooks without one stayed capped until 2.1.268. |
| 2.1.214 | Exit codes | Exit code 2 was silently downgraded to a pass-through when the hook's stdout JSON failed schema validation. It now blocks. |
| 2.1.233 | `Notification` | `Notification` hooks were silently skipped for permission prompts under Claude Desktop and VS Code. They now fire. |
| 2.1.275 | Matchers | A `SubagentStop` hook with a specific `matcher` also fired for every stopping subagent whose agent type was empty. |
| 2.1.285 | Background processes | A synchronous hook that started a background process (`some-daemon &`) holding stdout open hung Claude Code. The hook now finishes shortly after its own process exits. |
| 2.1.290 | `updatedInput` | Some permission rules and safety checks were not re-applied after a hook rewrote the input with `updatedInput`. |
| 2.1.292 | Permissions | A hook `allow` (or auto mode) skipped the prompt for file reads from network (UNC) paths. |
| 2.1.295 | Output | Hooks in background sessions inherited `FORCE_COLOR=3`, which put color escape codes into the output Claude reads. |
| 2.1.295 | Async | An async hook's JSON output was ignored when printed over several lines, and an async `SessionStart` hook's unchanged context was re-added on every resume. On older clients, emit async JSON on one line (`jq -c`). |
| 2.1.304 | `PreToolUse` | A `PreToolUse` hook's deny reason was replaced by a timeout error when an Agent SDK callback hook on the same tool call timed out. |
| 2.1.304 | Headless runs | A plugin could keep a headless run going past `--max-turns`, Stop or ended input by spawning or re-running subagents. |

## Behaviour changes from 2.1.317

Hook behaviour changes, by release window, that bear on how a hook is written or debugged. Unlike the table above these describe current behaviour; they live here because the rule is at its size ceiling. Pure display fixes are left out.

### 2.1.317–2.1.321

- `PostToolUse` hooks now run for a tool call that finishes after a new message interrupted the turn, with up to 10 s to finish (2.1.319). A PostToolUse hook can no longer replace the `AskUserQuestion` answer or the `ExitPlanMode` plan in Cowork cloud sessions (2.1.321).
- A `PreToolUse` `mcp_tool` hook whose answer exceeds 16 MiB now refuses the tool call instead of being skipped, the same fail-closed stance as the rule's 2.1.288 note (2.1.321).
- A PreToolUse `ask` is no longer lost when another hook's `defer` finished first and could not be honoured; embedding apps get their own hook's `ask` reason when several hooks ask (2.1.321). A large hook output no longer points Claude at the file holding another hook's output from the same tool call (2.1.321).
- Hook matchers, deny/ask rules and `disallowedTools` written with a claude.ai connector's terminal name (`mcp__claude_ai_Slack`) apply in Claude Desktop too (2.1.319).
- Self-hosted runners: `--trust-workspace false` also stops hooks declared in repository settings files and in skills (2.1.319).
- Agent SDK hook callbacks accept `onFailure: "block"`, the option command and HTTP hooks gained in 2.1.295 (2.1.317).
- Remote sessions no longer run `UserPromptSubmit` hooks on a permission answer replayed after a restart (2.1.321). A `Setup` hook's `CLAUDE_ENV_FILE` reaches Bash in cloud sessions (2.1.318).
- Fixed: Windows `FileChanged` hooks with `watchPaths` stopped after the first shell command when the drive letter was lowercase (2.1.321). OTel `num_hooks`/`num_success` leave out two built-in hooks in non-interactive sessions (2.1.321), so a count compared across versions shifts by two.

### 2.1.322–2.1.325

- `PreCompact`, `PostCompact` and post-compaction `SessionStart` hooks receive `agent_id`/`agent_type` when a subagent compacts (2.1.323), so a compaction hook can tell a subagent's compaction from the main session's.
- `-p`/SDK sessions send a progress heartbeat every 30 s while hooks run long, so a host no longer ends the turn as hung (2.1.323).
- When a tool's permission check errors after a `PreToolUse` hook returned "allow", Claude Code decides as if no hook answered; on an error over `PermissionRequest`-rewritten input it asks again or refuses (2.1.323). See `.claude/rules/agentic-permissions.md` § Unattended Skills, Foreign Repos and Rule Scope.
- `EnterWorktree` refuses a `WorktreeCreate` hook path that runs through a symlink inside the project, so the hook must print the real path (2.1.325). `--worktree` no longer skips a plugin `WorktreeCreate` hook from `CLAUDE_CODE_PLUGIN_SEED_DIR` on first run (2.1.325).
- `mcp_tool` hooks are no longer skipped after a momentarily refused token refresh, and deny/ask rules and hooks for the Artifact tool apply in all cloud sessions (2.1.325).
- `CLAUDE_CODE_RESUME_INTERRUPTED_TURN` no longer re-runs a turn that a hook's `continue: false` stopped (2.1.323). HTTP hooks no longer fail with 500 on Linux under `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB` with the sandbox off (2.1.323).
- Cloud scheduled tasks: a `PostToolUse` hook from your own settings can no longer replace the plan in `ExitPlanMode`'s result (2.1.323).

### 2.1.326–2.1.330

- **`"decision": "block"` holds in more cases (2.1.326).** A hook that prints one on every run may start blocking calls it used to let through, so emit it only on the branch that means to block.
- `PreToolUse` `updatedInput` is kept when more than one hook answers a tool call, and the rewrite runs in more cases (2.1.326). A PreToolUse hook that exits 127 gets an error saying its check may not have run, and hook failures and blocks show in the transcript with their reason (2.1.326).
- Commands a permission hook or SDK host rewrites while approving stay sandboxed if the original was checked as sandboxed, unless the approver adds `dangerouslyDisableSandbox: true` (2.1.326); a `PermissionRequest` rewrite to a sandbox-excluded command runs outside the sandbox (2.1.327).
- `allowedHttpHookUrls` and `httpHookAllowedEnvVars` apply differently to hooks from managed settings, and HTTP hooks ignore `Content-Length`/`Transfer-Encoding` in `headers` (2.1.326).
- Managed `PostToolUse` hooks no longer fire for calls refused before they ran; `PostToolBatch` receives most of those calls, not marked as refused (2.1.327).
- `onFailure: "block"` extends to `mcp_tool` hooks, matching command and HTTP hooks (2.1.327). In Code Mode, a PreToolUse hook that errors no longer refuses a script's tool call, matching behaviour outside Code Mode, so set `"onFailure": "block"` on any hook that must refuse (2.1.329).
- Code Mode does not run `UserPromptSubmit` hooks (managed ones included) on script output; redact it with PostToolUse `updatedToolOutput` (2.1.327).
- `CLAUDE_CODE_DISABLE_DEFERRED_TOOL_RESUME` stops `claude -p --resume`/`--continue` from running a tool call a hook deferred (2.1.327).
- Agent hooks no longer run past their timeout while compacting (2.1.327). Failures now show for SubagentStop on background agents, SessionEnd at `/clear` and `/resume`, and CwdChanged/FileChanged hooks in fullscreen (2.1.327).
- Stop and SubagentStop hooks list a Monitor's script as `monitor`, not `shell`, in `background_tasks` (2.1.329).
- The trust dialog names where a folder's hooks are declared, and managed-settings hooks that fail to load warn in non-interactive hosts (2.1.329). `/status` lists hook matchers that never match (2.1.327).
- Env vars a SessionStart hook writes are no longer lost with `claude -p --continue` (2.1.330).

### 2.1.331–2.1.332

- **`PreSkillShellCommand` (2.1.332)** is a new event that can refuse a skill's or command's inline (`!`) shell lines while the skill loads. `UserPromptSubmit` still runs first, before skill and command expansion (2.1.299), so it gates the whole prompt while `PreSkillShellCommand` gates each embedded line. On 2.1.331 and older a settings file that names the event opens a dialog at start, so a hook config using it needs that version floor. It takes `command`, `http` and `mcp_tool` hooks; a `prompt` or `agent` hook cannot run, and every command it matches is blocked. Input fields and decisions: [`docs/rules/hooks-reference.md`](rules/hooks-reference.md). `health-plugin`'s `check-hooks.sh` accepts the name.
- A `PermissionDenied` hook's `retry: true` tells Claude to make the refused call again only if it asked for that call (2.1.331).
- Stop hooks that read the transcript no longer miss the last reply in Claude Desktop, and SubagentStop hooks wait for it too (2.1.331).
- A blocking or failing hook's output over about 50,000 characters is shortened, and endless hook output no longer freezes the session or eats memory in most cases (2.1.332).
- A PreToolUse hook's `ask` reason shows on terminal Read/Grep/Glob/Edit/Write prompts (2.1.332). A hook's reason for stopping a forked skill no longer shows twice (2.1.331).
- Fixed: a freeze when a hook `if:` condition or permission rule with several wildcards was checked against a long command (2.1.332).

### 2.1.333–2.1.339

- **`Interrupt` (2.1.335)** is a new event; its input is in the rule. A hook config that names it needs that version floor, as with `PreSkillShellCommand` above. `health-plugin`'s `check-hooks.sh` accepts the name.
- MCP server details that hooks receive have `built_in` (2.1.337): Claude Desktop sets it on its own servers, some of which run commands or control the computer. A hook that trusts a server by name should check it.
- Managed `PostToolUse` rewrites (2.1.334): when a tool cannot use a rewrite, Claude gets an error that says so. Return the tool's own output shape.
- Read's PDF page images (2.1.335): read them while the call and its `PostToolUse` hooks run, not afterwards.
- `CwdChanged` / `FileChanged` (2.1.334): `watchPaths` from HTTP hooks is honoured, and a slower hook from an earlier `cd` no longer replaces a later one's paths.
- Plugin `SessionStart` hooks are no longer skipped when the plugin finishes loading after the session starts (2.1.334); a mod on that event can hear it twice.
- `TaskCompleted` hooks get the updated subject and description when the same update changes them (2.1.334).
- A plugin's hooks are no longer sometimes dropped after `/reload-plugins` (2.1.336). `/hooks` shows plugin hooks whose matcher the event does not take (2.1.334).
- Enterprise Admin Console organizations can supply hooks and a status line in managed settings, and managed hooks no longer get the organization's `ANTHROPIC_BASE_URL` (2.1.336).
- Agent SDK `PreCompact` callback hooks: a block carries its reason (2.1.334).
- Windows (2.1.339): temp paths use long names where `%TEMP%` is an 8.3 short name. A hook or permission rule that names the short path should name the long one.

### 2.1.340–2.1.353

- Input fields (2.1.345, 2.1.348), `SubagentStop` with `SubagentHandback` (2.1.353, reverted in 2.1.354), async exit code 2 (2.1.345), frontmatter approvals in auto mode (2.1.345) and `CLAUDE_ENV_FILE` (2.1.347) are in the rule; `mcp_tool` failure handling (2.1.353, reversed in 2.1.354) is in `prompt-agent-hooks.md`.
- `disableAllHooks` in user settings wins over a project's `.claude/settings.json`, not over `settings.local.json` (2.1.353).
- `PostToolUse` gets little or no output from a command that was moved to the background: one with `sleep` (2.1.349), or one over a minute old when a subagent has a message, on third-party providers or with telemetry off (2.1.352). `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS=1` avoids it and turns off all background tasks.
- When a `PreToolUse` hook defers several calls in one reply (`-p`, SDK), the first stays deferred and Claude is told to retry the others (2.1.349).
- `InstructionsLoaded` fires for a subfolder's `AGENTS.md` (2.1.346), after `/cd` (2.1.348), and for plugin hooks as `claude -p` starts (2.1.347).
- Hooks in project settings get the correct `$CLAUDE_PROJECT_DIR` after `/cd`, and a `CLAUDE.md` that a `SessionStart` hook creates is read (2.1.345). `SessionStart` messages show after `/clear` (2.1.347).
- `claude -p` warns on stderr when it continues although a managed hook could not run, timed out or returned invalid JSON (2.1.348).
- HTTP hooks at `localhost` are no longer refused, and auto mode no longer refuses actions that a hook changed (2.1.340).
