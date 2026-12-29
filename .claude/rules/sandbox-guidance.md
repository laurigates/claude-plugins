---
created: 2026-03-03
modified: 2026-12-29
reviewed: 2026-09-16
paths:
  - "**/skills/**"
  - "**/SKILL.md"
  - "scripts/**"
  - ".claude/hooks/**"
---

# Sandbox Guidance for Skill Authors

Claude Code on the web (claude.ai/code) runs in a sandboxed environment with specific constraints. This rule documents those constraints and best practices for writing skills that work in both local and remote environments.

## Environment Detection

### `CLAUDE_CODE_REMOTE`

Set to `"true"` when Claude Code is running in a web/remote session. Not set (or empty) in local CLI sessions.

```bash
# Defensive form — avoids unbound variable errors under set -u
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0  # Skip in local sessions
fi
# Remote-only logic here
```

Use the defensive `${CLAUDE_CODE_REMOTE:-}` form in scripts (rather than `$CLAUDE_CODE_REMOTE`) to avoid `unbound variable` errors when `set -u` is active.

### Smoke-Testing Remote Behavior Locally

Simulate the remote environment without needing a web session:

```bash
CLAUDE_CODE_REMOTE=true bash scripts/install_pkgs.sh
```

Run twice to verify idempotency:

```bash
CLAUDE_CODE_REMOTE=true bash scripts/install_pkgs.sh  # installs
CLAUDE_CODE_REMOTE=true bash scripts/install_pkgs.sh  # should skip (already installed)
```

---

## Network Access

The web sandbox enforces a **"Limited" network allowlist**. Skills must only download from these confirmed-reachable domains:

| Domain | Used For |
|--------|----------|
| `github.com` | Release binaries, git operations |
| `raw.githubusercontent.com` | Install scripts (e.g., helm get-helm-3) |
| `releases.hashicorp.com` | Terraform, vault binaries |
| `pypi.org` | Python packages via pip |

**Do not assume** npm registry (`registry.npmjs.org`), Docker Hub, arbitrary apt mirrors, or other CDNs are reachable.

> **Note (2.1.243)**: The sandboxed Bash tool prompt no longer enumerates the allowed hosts. A request to an unlisted host is now attempted (and surfaces an approval prompt) rather than assumed pre-blocked, so skill authors should not treat the domain table above as an exhaustive hard allowlist derivable from the tool's own prompt.

### Network Mode Configuration

Network access mode is configured in the Claude Code web UI settings — not via code. If a skill requires access beyond the "Limited" allowlist, document this requirement explicitly and instruct users to enable "Full" network access in their web session settings.

---
### Denied Domains

`sandbox.network.deniedDomains` blocks specific domains even when a broader allowedDomains wildcard permits them (2.1.113+):

```json
{
  "sandbox": {
    "network": {
      "deniedDomains": ["evil.example.com", "*.tracking.io"]
    }
  }
}
```

Use to carve out exceptions from broad allow wildcards without restricting other traffic.

### Strict Allowlist — no prompting for non-allowlisted hosts (2.1.219+)

`sandbox.network.strictAllowlist: true` denies any host not on `sandbox.network.allowedDomains` outright, with no permission-prompt fallback. Use when a skill must never reach an unexpected host, even with user approval.

On macOS, when a dev server cannot bind a local port inside the sandbox, the error now points to `sandbox.network.allowLocalBinding` (2.1.281).

### HTTP Hook Hosts (2.1.339+)

With the Bash sandbox on, `sandbox.network.allowedDomains` must also list the host of each `type: "http"` hook; see `hooks-reference.md` § Hosts under the Bash sandbox. When auto mode's safety check cannot run, Claude asks about a new host instead of refusing it (2.1.339). It no longer asks to approve commands such as `npm install` that cannot work because managed settings give the sandbox no network (2.1.336).

macOS: `sandbox_apply: Operation not permitted` names the likely cause, another sandbox (2.1.333). Sandboxed `git` accepts a corporate CA trusted through the keychain or `NODE_EXTRA_CA_CERTS` (2.1.334).

### Blocked Hosts and Local Ports (2.1.349+)

A command to a host that is not allowed fails at once, and the user is asked after the turn; Claude then retries (2.1.349). A skill's first network call can therefore fail and succeed later, so do not read that failure as "host down". `sandbox.network.allowLocalPorts` opens specific localhost ports on macOS (2.1.352). Node `fetch` that cannot reach an allowed host needs `NODE_USE_ENV_PROXY=1` (2.1.352).

### Per-Command Network Grants — `allowed_domains` (2.1.271+)

Under auto mode with sandboxing, a `Bash`/`PowerShell`/`Monitor` call can carry `allowed_domains`: the hosts that one command needs are reviewed alongside the call itself and opened for it alone, rather than granted against the session-wide allowlist. This is a narrower, per-invocation network grant model distinct from the static domain table above — relevant when authoring a skill that runs under auto mode.

## Filesystem

### Writable Paths

| Path | Notes |
|------|-------|
| `/usr/local/bin` | Writable without sudo; use for binary installs |
| `$TMPDIR` / `mktemp -d` | Standard temp directory; clean up after use |
| `$CLAUDE_PROJECT_DIR` | Project working directory |

The sandbox runs as **root**, so `sudo` is unnecessary for writes to `/usr/local/bin`.

`claude mcp add` / `remove` report a failure when the sandbox prevents writing the config (2.1.283).

### New Repositories and Startup Files (2.1.346–2.1.349)

- macOS: `sandbox.allowNewRepositories` lets sandboxed commands clone or create repositories inside the project (2.1.346).
- Shell startup files run in an empty folder (macOS and Linux), so project-only aliases and functions do not load (2.1.349). Set variables under `env` in settings.
- Linux: the sandbox starts the system `bwrap` and `socat` whatever comes first on `PATH` (2.1.346).

### Git Worktree Write Allowlist (2.1.149+)

When working in a git worktree, the sandbox write allowlist previously covered the **entire main repo root**, letting sandboxed commands write anywhere in the primary checkout. As of 2.1.149 it is narrowed to only the shared `.git` directory — and even there, `hooks/` and `config` are denied. Sandboxed writes that relied on reaching back into the main repo from a worktree will now be blocked; scope writes to the worktree itself.

A separate Linux sandbox bug (fixed 2.1.239) made a nonexistent `.git/config.worktree` file unreadable in repos with `extensions.worktreeConfig` set, breaking every sandboxed git command in those worktrees. If sandboxed git commands in a linked worktree failed mysteriously before 2.1.239, this was the cause — no workaround is needed on current versions.

### Sandbox Startup Robustness (2.1.176+ / 2.1.178+ / 2.1.179+)

A run of fixes made the Linux sandbox tolerate common repo shapes that previously broke startup or bloated the Bash tool description:

| Version | Fix |
|---------|-----|
| 2.1.176 | Linux sandbox no longer fails to start when `.claude/settings.json` is a **symlink with an absolute target** (common in dotfile/chezmoi setups where settings are symlinked from a managed location). |
| 2.1.178 | Linux sandbox no longer fails to start when `.claude/skills` or `.claude/hooks` is a **symlink** (e.g. shared skill/hook directories linked into a repo). |
| 2.1.179 | A `sandbox.denyRead`/`allowRead` glob spanning a **large directory tree** no longer expands into an enormous Bash tool description — the glob is kept compact instead of enumerating every matched path, which had been inflating per-turn context. |

If a sandboxed session previously failed to start in a repo that symlinks `.claude/` paths, that should now work without unlinking them.

### Symlink, Plugin-Dir and Glob Hardening (2.1.299)

- A sandboxed command can no longer write into a `--plugin-dir` folder; plugin code runs outside the sandbox, so a write there was a sandbox escape.
- On macOS, a denied path was reachable through a symlink; fixed. `allowRead`/`allowWrite` globs are re-checked when their root is replaced by a symlink.
- `denyRead`/`allowRead` globs containing braces, parentheses or backslashes parse the same in settings checks and in the sandbox, so such a deny no longer matches differently at the two layers.
- Also fixed: the WSL2 `bwrap` mkdir failure, and an empty `.config.json` left by a sandboxed command that made sign-in, MCP and trust appear lost. If those symptoms appear on an older version, that file is the cause.

### Startup-File, Symlink and Background Hardening (2.1.309–2.1.314)

- Sandboxed Bash on macOS and Linux no longer runs the shell's startup files outside the sandbox before each command.
- macOS `denyWrite` globs apply at the real path when the folder is reached through a symlink.
- Linux write denies no longer lift when a background command outlives the session.

Later fixes: sandbox protections apply to a worktree entered by `claude -p --resume` or `--continue` (2.1.314), and Linux sandboxed Bash no longer fails with `bwrap: Can't create file` when a `--plugin-dir` folder is also an added directory under `blockReadsOutsideWorkingDirectories` (2.1.311). The Bash tool description no longer claims the working directory always persists between calls (2.1.311), so a skill should not rely on a `cd` carrying over; pass absolute paths.

Diagnostics: `/sandbox` and the startup warning name Ubuntu's AppArmor restriction on user namespaces, and how to lift it, when it keeps bubblewrap from starting (2.1.310). A `denyRead` glob with brackets that are not a character class no longer stops the sandbox from starting (2.1.304).

### Worktree, Nested-Skill and Proxy Changes (2.1.319–2.1.321)

- Security: a sandbox escape when creating a worktree (2.1.319) and a read-only Bash command running outside the sandbox without a prompt (2.1.321) are fixed.
- With the sandbox on, nested `.claude/skills` folders below the start folder load only when Claude Code starts there or after `/cd` (2.1.319); see `skill-development.md` § Nested `.claude/skills` Directories.
- `CLAUDE_CODE_PROXY_RESOLVES_HOSTS` can no longer come from settings files where the host manages the network; set it in the process environment (2.1.319).
- Cloud sessions no longer report an allowed host as "probably not allowed" when the proxy could not connect (2.1.321), so that message on an older client is not evidence the host is off the allowlist. `pkill`/`pgrep`/`pidwait` no longer match the session's own parent processes (2.1.321).
- Mods Claude writes turn on in auto and bypass modes even under managed `allowUnsandboxedCommands: false` (2.1.321); see `agentic-permissions.md` § Prompt, Rule and Mod Changes.

### Worktree, Symlink and Protected-Path Changes (2.1.323–2.1.325)

- **Worktrees:** on macOS and Linux the sandbox makes `git worktree add`/`move`/`remove` fail read-only, and commits fail in a worktree the session was not started in or given, even one inside the project (2.1.323). A worktree-based skill run under the sandbox must create its worktree outside the sandboxed command (the `EnterWorktree`/`isolation: worktree` path) or be granted the folder.
- **Protected `.claude` paths:** sandboxed writes to `.claude` settings, skills, agents, commands and hooks are refused in added directories too, as in the launch folder (2.1.325). Claude gets a note when a sandboxed `git checkout`, `git stash` or autostash pull cannot update protected `.claude` files (2.1.325).
- **Symlinks:** write access granted through a symlink that leads elsewhere or to a missing path is ignored, so grant the real path (2.1.323). `glab config set` without `--global`/`--host` fails read-only (2.1.323).
- **Settings validation:** start-up stops when a `--settings` file is not valid JSON and has a `sandbox` key, and `-p`/SDK stop at start-up when sandbox-enabling settings fail validation instead of running Bash unsandboxed (2.1.323).
- **Cloud sessions** (web, cloud scheduled tasks, Cowork) start despite `sandbox.failIfUnavailable`, because the hosted container has no command sandbox (2.1.325).
- **Credentials:** sandbox helper programs (network bridge and the like) run without Claude Code's sign-in tokens and API keys (2.1.325). ripgrep and internal git commands run without most credentials, so a credential helper or hook under such a git command no longer finds them (2.1.323).
- Security fixes: the sandbox did not fully protect a worktree's settings and hooks or a linked worktree's shared git folder, and sandboxed commands could write to the native updater's folder (2.1.325); the sandbox could switch off mid-session, `excludedCommands` let unnamed commands run outside it, and sandboxed commands could read file checkpoints (2.1.323).

### Home-Folder, `.git` and Rewrite Changes (2.1.326–2.1.330)

- **Sensitive home folders (2.1.326):** sandboxed commands on macOS, Linux and WSL no longer write to some sensitive home folders by default. Allow one with `sandbox.filesystem.allowWrite` in user or managed settings; a project setting cannot grant it.
- The sandbox sets aside unexpected entries in a repository's `.git` folder after a command, keeps its state across a session until `/sandbox` or `/cd`, and on Linux/WSL creates missing `--add-dir` folders before each sandboxed command (2.1.326). With auto-allow off it asks before env-var-setting lines (2.1.326).
- **Rewritten commands:** a command that a permission hook or SDK host rewrites while approving stays sandboxed if the original was checked as sandboxed; the approver can add `dangerouslyDisableSandbox: true` (2.1.326). A `PermissionRequest` rewrite that turns it into a sandbox-excluded command runs outside the sandbox (2.1.328). Claude sees when a sandbox-exempt command stayed sandboxed because its permission check relied on the sandbox (2.1.327).
- A sandbox that cannot start (without `sandbox.failIfUnavailable`) is reported by refusing the next sandboxed Bash command (2.1.328).
- `claude mcp serve` ignores `sandbox.excludedCommands`, and `/rewind` skips some files with the sandbox on (2.1.326). `--worktree` with a relative `--add-dir` changes which folder the Bash sandbox gets (2.1.327).
- On Linux, `/sandbox` no longer lists `allowUnixSockets` entries as allowed, because they do not open those sockets there (2.1.329). The macOS error for over-long sandbox deny lists names the long lists (2.1.330).

### Temp-Disk, Compression and Token-Prefix Notes (2.1.331–2.1.332)

- Sandboxed Bash commands no longer fail to start on a full temp disk when sandbox file rules keep commands out of the temp directory (2.1.331).
- `CLAUDE_CODE_DISABLE_RESPONSE_COMPRESSION` (2.1.331) is for proxies that cut off compressed responses. Upstream advises against it for self-hosted runners and Remote Control for now.
- Self-hosted runner `CLAUDE_CODE_OAUTH_TOKEN` values can start `oat02-` as well as `oat01-` (2.1.332). A proxy rule, log scrubber or secret pattern must mask the whole value rather than match one prefix.

### Nested User Namespaces on Linux — `sandbox.allowNestedUserNamespaces` (2.1.305+)

Opt-in setting that lets sandboxed commands on Linux create user namespaces, which Chromium and rootless podman need. Upstream warns that it lets those commands get around the sandbox's file protections, so enable it only for a skill that must run such a tool.

### Apple Events on macOS — `sandbox.allowAppleEvents` (2.1.181+)

`sandbox.allowAppleEvents` is an **opt-in** setting that lets sandboxed commands send Apple Events on macOS (e.g. to script Finder, Terminal, or another app via `osascript`). It is off by default because Apple Events cross the app-isolation boundary; enable it only for commands that genuinely need to drive another macOS app:

```json
{
  "sandbox": {
    "allowAppleEvents": true
  }
}
```

macOS-only — the setting has no effect in the Linux web sandbox.

### Disabling Filesystem Isolation Only — `sandbox.filesystem.disabled` (2.1.216+)

`sandbox.filesystem.disabled: true` skips filesystem sandboxing while keeping network egress control active — useful when a skill needs unrestricted local file access (e.g. tooling that writes outside the working directory) but should still have its outbound network traffic gated.

### Ask Before Opening a Path — `sandbox.filesystem.ask` (2.1.354+)

`sandbox.filesystem.ask` lists paths that sandboxed commands cannot open until the user allows them on a prompt. It sits between `denyRead` (never) and the default (no prompt).

### Deny Rule Matching and Violation Detail (2.1.224+)

A `denyRead`/`denyWrite` glob is matched with or without a trailing slash as of 2.1.224 — `~/.aws/` and `~/.aws` deny identically (a bare trailing slash was previously silently bypassable on Linux and macOS). When a sandboxed command is denied, the Bash tool result now includes which file or network access was denied and why, instead of a bare failure — read that detail before retrying a blocked command differently (see `.claude/rules/handling-blocked-hooks.md`).

### Temp Directory Pattern

```bash
tmp_dir=$(mktemp -d)
# ... download and extract to tmp_dir ...
cp binary "$tmp_dir/binary" /usr/local/bin/
rm -rf "$tmp_dir"
```

### `$TMPDIR` Consistency (2.1.154+)

Before 2.1.154, `$TMPDIR` could resolve to **different directories** in sandboxed vs unsandboxed Bash commands within the same session — a file written to `$TMPDIR` by one command was not necessarily visible to the next. As of 2.1.154 `$TMPDIR` resolves to the same path across both, so handing a temp path between sandboxed and unsandboxed steps is safe. When `CLAUDE_CODE_TMPDIR` is set, sandboxed Bash can write to that `$TMPDIR` (2.1.281).

---

## Base Image

The web sandbox base image includes standard language runtimes and system tools but **does not** include infrastructure/DevOps tooling.

### Available by Default

| Tool | Notes |
|------|-------|
| `bash`, `curl`, `tar`, `gzip` | Standard shell utilities |
| `apt` | Package manager (e.g., install `unzip`) |
| `pip` | Python package manager |
| Python, Node.js, Go, Rust runtimes | Language toolchains |
| `git` | Version control |
| `jq` | JSON processing |

### Requires Explicit Install via SessionStart Hook

| Tool | Install Method |
|------|---------------|
| `helm` | `raw.githubusercontent.com` install script |
| `terraform` | Binary from `releases.hashicorp.com` (`.zip`) |
| `tflint` | GitHub release binary (`.zip`) |
| `actionlint` | GitHub release binary (`.tar.gz`) |
| `helm-docs` | GitHub release binary (`.tar.gz`) |
| `gitleaks` | GitHub release binary (`.tar.gz`) |
| `just` | GitHub release binary (`.tar.gz`) |
| `pre-commit` | `pip install pre-commit` |
| `unzip` | `apt-get install -y unzip` (needed for `.zip` extractions) |

The GitHub CLI is not guaranteed either. Where it is missing, Claude Code supplies a built-in, REST-only `gh api`: on self-hosted runners with Anthropic-managed git (2.1.287) and in cloud sessions (2.1.288). A refused `gh` subcommand prints its `gh api` equivalent and `--paginate` follows every page (2.1.288). Since 2.1.290 the cloud built-in refuses a non-github.com host set in `GH_HOST`/`GH_REPO`. A remote skill that needs `gh pr`/`gh issue` beyond REST calls should install `gh` in its SessionStart hook or fall back to `gh api`.

---

## Environment Variables

| Variable | Set When | Purpose |
|----------|----------|---------|
| `CLAUDE_CODE_REMOTE` | Web sessions only | `"true"` in remote sessions |
| `CLAUDE_ENV_FILE` | Always (when hooks run) | File path for persisting env vars across hook calls |
| `CLAUDE_PROJECT_DIR` | Always (hooks, MCP stdio servers as of 2.1.139) | Project root directory; plugin configs can reference `${CLAUDE_PROJECT_DIR}` in commands |
| `CLAUDE_PLUGIN_ROOT` | Frontmatter hooks only | Root of the loaded plugin |
| `CLAUDE_CODE_DISABLE_CRON` | Set to stop scheduled cron jobs mid-session (2.1.72+) | Session cron management |
| `CLAUDE_CODE_SESSION_ID` | Always (incl. stdio MCP server subprocesses as of 2.1.154) | Session ID matching hook `session_id` -- available in Bash tool subprocesses (2.1.132+) |
| `CLAUDECODE` | Stdio MCP server subprocesses (2.1.154+) | Set to `1` so MCP servers can detect they were launched by Claude Code |
| `CLAUDE_CODE_SAFE_MODE` | Troubleshooting (2.1.169+) | Equivalent to the `--safe-mode` flag — starts Claude Code with **all customizations disabled** (CLAUDE.md, plugins, skills, hooks, MCP servers) |
| `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB` | Set to `1` (2.1.83+) | Strips Anthropic and cloud-provider credentials from subprocess environments (Bash tool, hooks, MCP stdio servers) |

> **Note (2.1.169) — Safe mode for troubleshooting**: the `--safe-mode` flag (and the `CLAUDE_CODE_SAFE_MODE` env var) starts a session with every customization disabled — CLAUDE.md, plugins, skills, hooks, and MCP servers all off. Use it to bisect whether a misbehaviour comes from the harness itself or from a custom skill/hook/plugin: if the problem vanishes in safe mode, it's in your customizations. Because skills and hooks are inert in safe mode, do not rely on a SessionStart install hook in a safe-mode session — install tools manually.

> **Note (2.1.139)**: `CLAUDE_PROJECT_DIR` is now passed to MCP stdio servers (matching the hook environment). Plugin `mcpServers` configs can reference `${CLAUDE_PROJECT_DIR}` in `command` / `args` / `env` without having to compute the path inside the server.
>
> **Note (2.1.154)**: Stdio MCP server subprocesses also receive `CLAUDE_CODE_SESSION_ID` (the current session ID) and `CLAUDECODE=1` in their environment, so a server can correlate work with the session and detect that it was launched by Claude Code.

### Persisting Environment Variables

Variables set inside a hook script do not automatically persist to Claude's tool calls. Use `CLAUDE_ENV_FILE` to persist them:

```bash
if [ -n "$CLAUDE_ENV_FILE" ]; then
  echo "PATH=/usr/local/bin:$PATH" >> "$CLAUDE_ENV_FILE"
  echo "NODE_ENV=development" >> "$CLAUDE_ENV_FILE"
fi
```

### PATH Bootstrap for Agent Subshells

Agent subshells spawned by the harness do **not** source the user's interactive shell config (`~/.zshrc`, `~/.bash_profile`). They start with a `/usr/bin:/bin`-only PATH and report `command not found: head` / `command not found: jq` even though the parent CLI shell has both. The fix is a SessionStart hook that prepends Homebrew bin directories to PATH via `$CLAUDE_ENV_FILE`. Guard each candidate directory with `[ -d ]` so the same script is safe in remote sandboxes where `/opt/homebrew` may not exist.

```bash
# scripts/path-bootstrap.sh
if [ -z "${CLAUDE_ENV_FILE:-}" ]; then exit 0; fi

prepend=""
for dir in /opt/homebrew/bin /opt/homebrew/sbin /usr/local/bin /usr/local/sbin; do
  [ -d "$dir" ] || continue
  case ":${PATH:-}:" in *":$dir:"*) continue ;; esac
  prepend="${prepend:+$prepend:}$dir"
done

if [ -n "$prepend" ]; then
  printf 'PATH=%s:%s\n' "$prepend" "${PATH:-/usr/bin:/bin}" >> "$CLAUDE_ENV_FILE"
fi
```

Wire it into `.claude/settings.json` under `hooks.SessionStart` with an empty matcher so it runs on every session start (including resumes and `/clear`).

---

## SessionStart Hook Patterns

### Standard Remote Install Script

```bash
#!/bin/bash
# scripts/install_pkgs.sh
# Remote guard — exit immediately in local sessions
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0
fi

# Idempotency guard per tool
if ! command -v helm >/dev/null 2>&1; then
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

if ! command -v gitleaks >/dev/null 2>&1; then
  tmp_dir=$(mktemp -d)
  curl -fsSL -o "$tmp_dir/gitleaks.tar.gz" \
    "https://github.com/gitleaks/gitleaks/releases/download/v8.21.2/gitleaks_8.21.2_linux_x64.tar.gz"
  tar -xzf "$tmp_dir/gitleaks.tar.gz" -C "$tmp_dir"
  cp "$tmp_dir/gitleaks" /usr/local/bin/
  rm -rf "$tmp_dir"
fi
```

### Settings.json Hook Configuration

```json
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "startup",
        "hooks": [
          {
            "type": "command",
            "command": "bash \"$CLAUDE_PROJECT_DIR/scripts/install_pkgs.sh\"",
            "timeout": 120
          }
        ]
      }
    ]
  }
}
```

Use `matcher: "startup"` to run only on new sessions (not on `/clear` or context compaction). Use `once: true` on the hook handler for truly one-time setup.

### Timeout Guidance

| Operation | Recommended Timeout |
|-----------|---------------------|
| Single binary install | 30–60s |
| Multiple tool installs | 120–300s |
| npm/pip dependency install | 120s |
| Full stack setup | 300s |

The default hook timeout is 600 seconds (10 minutes), but explicit timeouts document intent and prevent runaway scripts.

---

## Credential Protection

`sandbox.credentials` (2.1.187+) blocks sandboxed commands from reading credential files and secret environment variables outright.

**Saved SSH, cloud and similar logins are unreadable by default since 2.1.341.** Allow one with `sandbox.filesystem.allowRead`, or all with `sandbox.credentials.preset: "none"`. A skill that runs `aws`, `gcloud`, `kubectl` or git over SSH should name this when the command reports missing credentials.

### Masking Instead of Denying — `mode: "mask"` (2.1.221+)

A credential-file entry can be configured with `mode: "mask"` instead of `deny`. On Linux and WSL, sandboxed commands read a sentinel copy of the file (the whole file, or just the spans an `extract` regex captures), and the sandbox network proxy substitutes the real value only on egress. On macOS, file masking is unsupported and falls back to `deny`.

### Structured Masking (2.1.224+)

Further masking options, all requiring `sandbox.network.tlsTerminate` and honored **only** from user, managed, or `--settings` settings — a project `.claude/settings.json` cannot configure them:

| Option | Masks |
|---|---|
| `extract` / `onExtractNoMatch` | A substring inside a structured env value |
| `decode: "jwt"` + `maskClaims` | Specific JWT claims |
| `awsPairs` / `sigv4` | Re-signs AWS requests after masking the underlying credential |

Sandboxed `git` no longer asks credential helpers to store the proxy login (2.1.283).

## Auto-Allow in Sandbox

### `autoAllowBashIfSandboxed` and Shell Expansions (2.1.139+; off by default since 2.1.325)

**Since 2.1.325 sandboxed Bash commands follow the normal permission flow by default.** Set `sandbox.autoAllowBashIfSandboxed: true` to keep running them without prompts; when managed settings turn the sandbox on, that key must be set in the highest-ranking managed source. A skill must not assume that the sandbox alone removes its prompts: on 2.1.325+ it still needs granular `allowed-tools` unless the user opted in. In auto mode it approves nothing since 2.1.345 (`auto-mode.md`). The rest of this section describes what the setting does when it is on.

The `autoAllowBashIfSandboxed` setting auto-approves Bash tool calls when the harness is running in a sandboxed environment. Before 2.1.139, the auto-approval **skipped** commands containing shell expansions like `$VAR` or `$(cmd)` — those still surfaced a permission prompt even though they were sandbox-safe. The fix means a sandboxed session no longer prompts for routine `git diff $(git merge-base HEAD origin/main)`-style invocations.

If you previously worked around the gap with explicit `Bash(... $VAR ...)` allow rules, you can remove them.

Three later fixes removed per-run prompts for inline code under sandbox auto-allow: inline scripts (`python3 -c`, `node -e`) containing `=` (2.1.285), heredocs with an unquoted delimiter and a body of plain text and simple `$VAR` references (`python3 <<EOF`, 2.1.288), and a heredoc piped into a command (`cat <<EOF | python3`, 2.1.290). On older clients each of these prompted every run.

### `sandbox.excludedCommands` Matches Every Part (2.1.277+)

An `excludedCommands` glob exempts a compound Bash command from the sandbox only when every part matches; before 2.1.277 one matching part exempted the whole command. The setting's own description said otherwise until 2.1.314 corrected it. Since 2.1.281 a pattern also matches `git rev-parse --git-dir`, programs named like shell builtins, and commit messages containing `[WIP]` or `#`.

Project and local `excludedCommands` entries are ignored when managed settings or `--settings` set `allowUnsandboxedCommands: false`, or managed settings set `allowManagedDomainsOnly: true` (2.1.282). A skill cannot rely on its repo's `.claude/settings.json` to exempt a command in those environments.

When the sandbox is enabled but cannot run, excluded commands ask before writing to the sandbox's write-list paths, and the unsandboxed fallback is refused (2.1.309).

### `NO_COLOR` / `FORCE_COLOR` Scoping (2.1.143+)

Setting `NO_COLOR` or `FORCE_COLOR` under `env` in `settings.json` previously also stripped Claude Code's own UI colours, because the variable was exported into the harness process. As of 2.1.143, these two variables are passed only to **subprocesses** — the harness UI keeps its colours. Configure them for tools (linters, formatters) without losing CLI usability:

```json
{
  "env": {
    "NO_COLOR": "1"
  }
}
```

### Managed-Only Sandbox Binary Overrides — `sandbox.ripgrep` (2.1.232+)

`sandbox.ripgrep` (the sandbox's ripgrep binary path) is honored only from user, managed, or `--settings` settings as of 2.1.232 — a project `.claude/settings.json` entry is ignored. The same restriction applies to `sandbox.bwrapPath`/`sandbox.socatPath`, and managed-settings overrides of any of the three now require explicit approval.

An invalid nested value in managed `sandbox` settings fails closed for that value, and the rest of the block still applies (2.1.283).

Since 2.1.285, project settings cannot widen or turn off an admin-required sandbox, replace the proxy behind a managed deny list, extend a strict allowlist, or reopen managed read-denies. A skill's repo `.claude/settings.json` cannot loosen a managed sandbox.

### Failing Closed When the Sandbox Can't Start — `sandbox.failIfUnavailable` (2.1.83+)

`sandbox.failIfUnavailable` exits with an error when the sandbox is enabled but cannot start, instead of silently running the command unsandboxed. Use it when a hard failure is preferable to an unnoticed unsandboxed fallback.

### `claude remote-control --sandbox` Removed (2.1.300)

`claude remote-control --sandbox` and `--no-sandbox` were removed and now exit with an error. Set `sandbox.enabled` in settings instead. The `/sandbox` menu option now reads "Sandbox commands", and `/sandbox` reports when its setting could not be saved (2.1.299).

## Multi-Agent Patterns in Sandbox

### Push Delegation

Sub-agents (spawned via the `Task` tool) can encounter TLS errors or sandbox blocks when performing `git push` or PR creation operations. Always delegate push/PR operations to the orchestrator agent:

```markdown
## Execution

1. Sub-agents: implement changes in worktrees, commit locally
2. Orchestrator: collect results, then push and create PRs sequentially
```

Do NOT allow sub-agents to push independently in web sessions.

---

## Skills That Work in Both Environments

### Decision Table

| Skill behavior | Local | Remote (web) |
|----------------|-------|--------------|
| Filesystem reads | ✓ Same | ✓ Same |
| `git status`, `git diff` | ✓ Same | ✓ Same |
| `git push` | ✓ Same | ⚠ Delegate to orchestrator in multi-agent |
| Install tools | N/A (pre-installed) | ✓ Via SessionStart hook |
| Network fetch (github.com) | ✓ | ✓ (in allowlist) |
| Network fetch (arbitrary) | ✓ | ✗ (blocked) |
| `/usr/local/bin` writes | ✓ | ✓ (runs as root) |

### Conditional Behavior Pattern

For skills that need different behavior in local vs remote:

```bash
#!/bin/bash
if [ "${CLAUDE_CODE_REMOTE:-}" = "true" ]; then
  # Remote-specific path
  INSTALL_DIR="/usr/local/bin"
  DOWNLOAD_TIMEOUT=30
else
  # Local path — assume tool is pre-installed
  if ! command -v mytool >/dev/null 2>&1; then
    echo "mytool not found. Install it with: brew install mytool" >&2
    exit 1
  fi
fi
```

---

## Quick Reference

### Remote Guard (copy-paste ready)

```bash
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then exit 0; fi
```

### Idempotency Guard (copy-paste ready)

```bash
if ! command -v <tool> >/dev/null 2>&1; then
  # install <tool>
fi
```

### Allowed Download Domains

```
github.com
raw.githubusercontent.com
releases.hashicorp.com
pypi.org
```

### Related Skills

- `/configure:web-session` — automates SessionStart hook setup for infrastructure tools
- `/hooks:session-start-hook` — generates SessionStart hooks for language dependencies

## Related Rules

- `.claude/rules/hooks-reference.md` — complete hook event reference and `CLAUDE_CODE_REMOTE` definition
- `.claude/rules/shell-scripting.md` — safe shell patterns for hook scripts
- `.claude/rules/skill-development.md` — skill creation patterns
