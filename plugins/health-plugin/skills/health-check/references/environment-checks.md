# health-check: environment checks (Step 1)

## Interpreting the 1a script output

If `check-settings.sh` emits `PROJECT_DIR_RESOLVED=<path>`, the workspace root had no `.claude/` but a single nested `*/.claude/settings.json` was found one level down (parent-workspace / monorepo layout). Note the resolved path in the report so the user knows which config was checked. If it emits `PROJECT_DIR_HINT=<msg>`, surface the hint — multiple nested configs were found and the user should re-run with `--project-dir` to target one.

`check-mcp.sh` walks `.mcp.json` from `--project-dir` up through its ancestors, stopping after `--home-dir` or the filesystem root, because Claude Code also loads `.mcp.json` from parent directories (issue #2666). It emits `MCP_SOURCE_COUNT=<n>` as the denominator for the `MCP_SOURCES:` block and one `SERVER: name=<n> file=<path>` line per server, so the report can name the file each server came from. A server name defined at more than one level is counted once against the nearest file; the outer copy is reported as `SERVER_SHADOWED: name=<n> file=<outer> shadowed_by=<nearer>`. Surface the source file (and any shadowing) in the report — parent-provided servers still need per-project approval via `enabledMcpjsonServers`. With no server found it reports `STATUS=OK` and `CONFIGURED=false` (formerly `STATUS=N_A`, #3580); an invalid `.mcp.json` still reports `STATUS=ERROR`.

`check-plugin-scope-lag.sh` compares every project-scope entry in `installed_plugins.json` with the user-scope entry of the same plugin, using a semver-aware sort (`sort -V`, so 2.9.0 < 2.10.0). Each project-scope install below the user-scope version is one `SEVERITY=WARN TYPE=scope_lag` row naming `PLUGIN=`, `PROJECT=`, `PROJECT_VERSION=` and `USER_VERSION=` (issue #3220). There is no allowlist: a deliberate pin also warns. Equal versions, a project pin newer than user scope, and a plugin with no user-scope entry are not findings; a missing registry or missing `jq` yields `STATUS=OK`. A lagging project keeps loading the old build after a user-scope update, so a fix that has shipped does not reach it. Report each row with the project path and both versions, and point to the `plugin-registry` skill (§ Which Install Loads, and Why a Project Can Run an Old Version) for confirming which version loads and repairing the entry. The check is read-only.

`check-hooks.sh` inventories settings hooks (`~/.claude/settings.json`, `<project>/.claude/settings.json` and `<project>/.claude/settings.local.json`, plus `settings.local.json` at the repository root when `--project-dir` is a subdirectory or a linked worktree, where 2.1.211+ saves local rules (#3581); `~/.claude/settings.local.json` is local scope for the home directory, so it counts only when the project is the home directory) and the hooks of every enabled plugin. Every plugin in `installed_plugins.json` is a candidate: `enabledPlugins` merges local over project over user, a plugin set to `false` is dropped, and a plugin with no entry at any scope falls back to its manifest `defaultEnabled` (default `true`), the same rule the usage scope applies. Each plugin is read from the one install that loads in this project: the project/local-scope entry in `installed_plugins.json` for this project if there is one, otherwise the user-scope entry. Plugins synced from claude.ai have no entry there and are added from disk as `<plugin>@synced`, on the terms in [audit-scopes.md](audit-scopes.md#usage-scope) (#3581). Each plugin's `<installPath>/hooks/hooks.json` is read, plus the `plugin.json` `hooks` field (a path, an inline event map, or an array of either). `HOOK_COUNT=` is the total, split into `SETTINGS_HOOK_COUNT=` and `PLUGIN_HOOK_COUNT=`. `PLUGINS_ENABLED=` counts enabled plugins with an install on disk, which is what `check-usage.sh` reports under the same key. `PLUGINS_UNRESOLVED=` counts plugins set to `true` with no install for this project (`--verbose` names them as `PLUGIN_UNRESOLVED:`); the registry scope reports those, not this check. Every `ISSUES:` row carries `SOURCE=settings` or `SOURCE=plugin:<name@marketplace>` plus `FILE=`. Finding types: `unknown_event` (not in the documented event list; Claude Code skips it, so its hooks never fire), `unknown_hook_type` (not `command`/`http`/`mcp_tool`/`prompt`/`agent`, or missing), `missing_command` (the first word is neither on PATH nor a file; for `bash`/`sh`/`zsh <script>`, the absolute script path does not exist), `missing_hooks_file`, `invalid_hooks_file` (not JSON, or no top-level `"hooks"` key), `ms_timeout` (1000 or more), and `high_timeout` (above `LIMIT=`: 300 s for `SessionStart`/`Setup`, 60 s otherwise). Report each finding with its `SOURCE` and `FILE`. With no hook configured it reports `STATUS=OK` and `CONFIGURED=false` (formerly `STATUS=N_A`, #3580).

Every 1a script emits only `STATUS=OK|WARN|ERROR`, a `REASON=` naming the first finding at the reported severity on `WARN`/`ERROR`, and an `ISSUE_COUNT=` equal to the rows under `ISSUES:` (INFO rows included), per `.claude/rules/structured-script-output.md`. Scripts that need bash 4 report `STATUS=ERROR TYPE=bash_too_old` under an older bash; `check-settings.sh` runs under bash 3.2. `check-settings.sh` and `check-mcp.sh` exit 1 on `ERROR` and 0 on `OK`/`WARN` (#3880).

### 1d. Permissions coverage (`check-permissions-coverage.sh`)

The script compares the commands a project's task files run with the Bash allow rules Claude Code would apply, so the report shows which recipe commands will prompt.

| Input | What is read |
|---|---|
| Allow rules | `permissions.allow` in `~/.claude/settings.json`, `<project>/.claude/settings.json` and `<project>/.claude/settings.local.json` (each reported as `<KEY>=OK\|MISSING\|INVALID`). `~/.claude/settings.local.json` is local scope for the home directory: Claude Code reads it only in a session started there, so it counts only when `--project-dir` is the home directory, as that project's local file |
| Rule forms | `Bash(<prefix> *)`, the legacy `Bash(<prefix>:*)`, any rule with `*` elsewhere, and bare `Bash` / `Bash(*)` (`BASH_ALLOW_ALL=true`). A trailing ` *` that is the only wildcard also matches the bare command |
| Commands | `justfile` / `Justfile` recipe lines, `Makefile` TAB-led recipe lines, `.pre-commit-config.yaml` `entry:` values (`SCANNED_FILES=`) |

Each line is split on `&&`, `||`, `;` and `|` outside quotes. A quoted string that continues onto later lines, a here-document body, a `#` comment and an `x=$(...)` substitution are skipped. The wrappers Claude Code strips before matching (`timeout`, `time`, `nice`, `nohup`, `stdbuf`, `command`, `builtin`, `noglob`) are dropped. Claude Code also strips a leading assignment of "certain known-safe environment variables" but does not publish the list; the docs name only `NODE_ENV`, so the script drops `NODE_ENV=…` and keeps any other assignment in the matched text (`FOO=1 npm test` is missing under `Bash(npm test *)`, because an allow rule does not match past it). Commands in Claude Code's built-in read-only set (`ls`, `cat`, `echo`, `pwd`, `head`, `tail`, `grep`, `find`, `wc`, `which`, `diff`, `stat`, `du`, `cd`) and shell keywords are not counted. A rule for one subcommand does not cover another: `Bash(npm run *)` leaves `npm install` missing.

| Key / row | Meaning |
|---|---|
| `TOOLS_FOUND=` / `TOOLS_COVERED=` / `TOOLS_MISSING=` | Distinct tools that need a rule, and how many have at least one command no rule matches |
| `TOOLS_UNRESOLVED=` (`TOOL=<word> STATE=unresolved FILE=` with `--verbose`) | First words that are not on PATH, not a file in the project and not `./`-prefixed: a shebang recipe's body, a word the line scanner misread, or a tool not installed. Not counted in `STATUS` |
| `TYPE=missing_permission` row | One per missing tool: `TOOL=`, `FILE=`, and the first unmatched command in `MSG=` |
| `UNUSED_RULE_COUNT=` (`UNUSED_RULE=` with `--verbose`) | Project or project-local rules whose tool no scanned file runs. Informational, never a finding |

Scoring: OK with no missing tool, WARN for one or more, however many (exit 0). A missing rule never scores ERROR: under auto mode a command with no allow rule goes to the classifier instead of prompting, so it costs latency rather than breaking the setup (#3578). ERROR (exit 1) means the script could not run: jq missing (`TYPE=missing_tool`), or bash older than 4. The script needs bash 4 or later; under macOS `/bin/bash` 3.2 it reports `STATUS=ERROR` with `TYPE=bash_too_old` rather than a coverage result. The check is read-only and has no `--fix` path.

### 1e. Marketplace enrollment (`check-marketplace-enrollment.sh`)

The local marketplace key (set by `claude marketplace add <name>`) is user-chosen and varies between installs (commonly `laurigates-claude-plugins`, sometimes `claude-plugins`), so the script identifies the marketplace by its stable `source.repo`: it reads `<project>/.claude/settings.json`, takes the first `extraKnownMarketplaces` entry whose `source.repo` equals `--repo` (default `laurigates/claude-plugins`), and counts the `enabledPlugins` keys ending in `@<that key>` whose value is `true`.

| Key / row | Meaning |
|---|---|
| `MARKETPLACE_REPO=` | The `source.repo` looked for |
| `PROJECT_SETTINGS=OK\|MISSING\|INVALID` | State of `<project>/.claude/settings.json` (`SETTINGS_FILE=` names it) |
| `MARKETPLACE_KEY=` | The local key of the matching entry; absent when none matches |
| `ENABLED_PLUGIN_COUNT=` | Plugins under that key set to `true` |
| `TYPE=not_enrolled` (ERROR) | No entry names the repo, or there is no settings file. The remedy is `/configure:claude-plugins --fix` |
| `TYPE=invalid_settings` (ERROR) | The settings file is not valid JSON |
| `TYPE=no_enabled_plugins` (WARN) | Enrolled, but no plugin under the key is `true` |

The script exits 1 on ERROR and 0 otherwise. It is read-only.

## Checks 1b, 1c

#### 1b. SessionStart smoke test

Check whether `scripts/install_pkgs.sh` (or any script registered in the `SessionStart` hook in `.claude/settings.json`) is executable and exits cleanly in both remote and local contexts. These runs execute project code, so the skill's `allowed-tools` does not pre-approve them; they go through the session's normal permission flow.

1. Locate the `SessionStart` hook command from `.claude/settings.json` (look for the `command` field).
2. If a script is found, run:
   ```bash
   CLAUDE_CODE_REMOTE=true bash <script-path>
   ```
   Capture exit code. Expected: 0.
3. Run again to verify idempotency — expected: 0.
4. Run with remote guard off:
   ```bash
   CLAUDE_CODE_REMOTE=false bash <script-path>
   ```
   Expected: 0 (typically a no-op).
5. Report:
   - OK: All three exit 0
   - WARN: Script exists but is not registered in settings.json hook
   - ERROR: Script exits non-zero, or script referenced in hook does not exist

#### 1c. Pre-commit config validator

If `.pre-commit-config.yaml` exists:

```bash
pre-commit validate-config .pre-commit-config.yaml
```

Report:
- OK: exits 0 (config is valid)
- WARN: `pre-commit` not installed — skip check, suggest `pip install pre-commit`
- ERROR: exits non-zero — show validation error

Permissions coverage (1d) runs as a script in Step 1a; see [1d. Permissions coverage](#1d-permissions-coverage-check-permissions-coveragesh).
