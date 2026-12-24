# MCP Server Management — Reference

Supporting material for [`mcp-management`](SKILL.md). Loaded on demand. The
decision tables, architecture overview, and quick reference live in `SKILL.md`;
this file carries the OAuth deep-dive, dynamic-discovery detail, troubleshooting
scripts, and full configuration-pattern examples.

## Server configuration examples

### Local server (stdio)

```json
{
  "mcpServers": {
    "my-local-server": {
      "command": "bunx",
      "args": ["-y", "<npm-package>"]
    }
  }
}
```

### Remote server (HTTP)

```json
{
  "mcpServers": {
    "my-remote-server": {
      "type": "http",
      "url": "https://mcp.example.com/mcp",
      "headersHelper": "/path/to/print-mcp-headers.sh"
    }
  }
}
```

`type` is required next to `url`: without it Claude Code reads the entry as a
stdio server and skips it with an error. For a server that signs in through
OAuth, leave out `headersHelper` and `headers`; a configured `Authorization`
header replaces the OAuth flow.

Never hardcode tokens. `headersHelper` is a command that reads the token from
your secret store and prints the headers as a JSON object (for example
`{"Authorization": "Bearer <token>"}`); Claude Code runs it at connect time.
For a stdio server, wrap its `command` in a secret manager instead
(`"command": "fnox", "args": ["exec", "--only", "MY_API_TOKEN", "--replace", "--", <original command and args>]`,
or `op run --`), so only that server sees the token. `${VAR_NAME}` references
(`"headers": {"Authorization": "Bearer ${MY_API_TOKEN}"}`, or in `env`) expand
only variables already exported in Claude Code's environment, which suits CI and
cloud sessions where secrets are injected as env vars.

Do not name a server `anthropic-skills`: that name is reserved, and a server
registered under it lists no skills or prompts (2.1.283).

## OAuth support for remote MCP servers

Remote HTTP and SSE servers can use OAuth:

1. Claude Code discovers OAuth metadata from `/.well-known/oauth-protected-resource`,
   then falls back to `/.well-known/oauth-authorization-server`
2. Discovery metadata is **cached** to avoid repeated HTTP round-trips on session start
3. User authorizes in the browser; token is stored and reused across sessions
4. If additional permissions are needed mid-session, **step-up auth** is triggered

### Step-up auth

When a tool requires elevated permissions not granted in the initial OAuth flow:

1. Server signals that additional scope is required
2. Claude Code prompts the user to re-authorize with the expanded scope — a
   re-authenticate prompt raised during the tool call itself (2.1.288) — or the
   call fails with `needs additional permissions`, naming the scope, and the
   server shows as needing authentication in `/mcp`
3. If the entry pins `oauth.scopes`, add the named scope there before
   authenticating again; Claude Code requests the pinned scopes, not the one the
   server named

### OAuth discovery caching

Metadata is cached per server URL. If a remote server changes its OAuth
configuration, force a refresh by `/mcp disable <server>` then
`/mcp enable <server>`, or by restarting Claude Code. The disable persists for
the project, so do not skip the second command.

### CLI authentication (2.1.186+)

`claude mcp login <server>` / `claude mcp logout <server>` authenticate or
de-authenticate a server from the command line, without opening the
interactive `/mcp` menu. Pass `--no-browser` to complete the OAuth flow over
SSH or another environment with no local browser.

## Dynamic tool discovery (`list_changed`)

Servers that support `list_changed` update their tool list without a session
restart:

1. Server declares `{"tools": {"listChanged": true}}` in its capabilities response
2. When its tool set changes, it sends `notifications/tools/list_changed`
3. Claude Code refreshes its tool list from that server automatically
4. New tools become available immediately in the current session

The same pattern applies to `resources/list_changed` and
`prompts/list_changed`, except in `claude -p` and Agent SDK sessions, which
refresh tools only. Capabilities are declared by the server during
initialization; Claude Code subscribes automatically with no client-side
configuration.

## Troubleshooting scripts

### Server won't connect

```bash
# Verify server command is available
which bunx  # or npx, uvx, go

# Test server manually
bunx -y @upstash/context7-mcp  # Should start without error

# Validate JSON syntax
jq empty .mcp.json && echo "JSON is valid" || echo "JSON syntax error"
```

After fixing the cause, `/mcp reconnect all` (interactive terminal, 2.1.284)
retries every server that failed to connect or needs authentication at once.

A server that connected before 2.1.287 and stops connecting after it: 2.1.287
added URL prompts from servers on the 2025-11-25 protocol. Add
`"bareElicitationCapability": true` to that server's MCP config entry.

#### Smoke-testing a stdio server by hand

Keep stdin open until every response you need has arrived. A stdio server reads
JSON-RPC from stdin and shuts down at EOF, so a burst pipe —
`printf '%s\n' '<initialize>' '<initialized>' '<tools/list>' | server` — closes
input right after the last write. The `initialize` reply usually makes it back;
the `tools/list` reply often does not, or comes back with **0 tools**, because
the server was already exiting when it got there.

Hold input open with a `sleep` between and after the messages:

```bash
INIT='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"smoke","version":"0"}}}'
INITED='{"jsonrpc":"2.0","method":"notifications/initialized"}'
LIST='{"jsonrpc":"2.0","id":2,"method":"tools/list"}'

{ printf '%s\n' "$INIT" "$INITED"; sleep 3; printf '%s\n' "$LIST"; sleep 8; } \
  | uvx <server-package> --transport stdio
```

Lengthen the trailing `sleep` for a slow-starting server, or read responses one
at a time from a client that keeps the pipe open.

A 0-tool `tools/list`, or a request that never gets a response, after a burst
`printf … |` pipe proves nothing about the server. Re-run with input held open
before concluding it exposes no tools. Observed 2026-10-05: a server that
returned 0 tools to the burst pipe listed all 24 when stdin was held open
(laurigates/mcu-tinkering-lab#711). This is the false-negative shape catalogued
in `agent-patterns-plugin:tool-result-traps` — an empty result read as an
absent one.

### Missing environment variables

```bash
# Every ${VAR} and ${VAR:-default} in .mcp.json, wherever it appears
grep -oE '\$\{[A-Za-z_][A-Za-z0-9_]*(:-[^}]*)?\}' .mcp.json | sort -u |
while IFS= read -r ref; do
  name=$(printf '%s' "$ref" | sed -E 's/^\$\{//; s/(:-.*)?\}$//')
  if jq -en --arg n "$name" 'env | has($n)' >/dev/null; then echo "SET: $name"
  else
    case "$ref" in
      *:-*) echo "DEFAULT: $name" ;;
      *) echo "MISSING: $name" ;;
    esac
  fi
done
```

Run it from the shell that starts Claude Code. It prints names, never values.

### OAuth remote server issues

| Symptom | Likely Cause | Action |
|---------|-------------|--------|
| Authorization prompt repeats | Token not persisted | Check token storage permissions |
| Step-up auth loop | Scope mismatch | Add the scope the server names to `oauth.scopes`, then authenticate again |
| Discovery fails | Server down or URL wrong | Verify server URL and connectivity |
| Cache stale | Server changed OAuth config | Disable/enable server to refresh |

### Client behaviors that look like server bugs

| Symptom | Cause / fix |
|---------|-------------|
| Tool description or server instructions cut off | Sent up front: capped at 4,096 chars (2.1.296; 2,048 before). Loaded through tool search: cut at 16,384 (2.1.295). Raise with `CLAUDE_CODE_MAX_MCP_DESCRIPTION_LENGTH` (2.1.280) |
| A server's tools absent from the session's tool list | `alwaysLoad: false` on the server defers all of its tools behind tool search (2.1.287); a tool whose own `_meta['anthropic/alwaysLoad']` is false stays deferred even when its `--mcp-config`, Agent SDK or plugin server is `alwaysLoad` (2.1.285) |
| One tool missing, MCP error names it | A tool name over 128 characters is left out instead of failing every request (2.1.292) |
| Server behaves differently after an upgrade, no config change | Stdio servers negotiate protocol 2026-07-28 by default on every install, Bedrock/Vertex/Foundry included (2.1.292); claude.ai connectors too (2.1.295), and cloud and Remote Control connectors (2.1.299). `MCP_PROTOCOL_NEGOTIATION=legacy` opts out |
| Connector-proxy or Anthropic-hosted MCP URL answers with a redirect and the call fails | No redirects are followed for these (2.1.299); point the config at the final URL |
| A tool is present but its parameters are missing | The API rejected the tool's schema, so the tool is now sent without parameters instead of failing the request (2.1.300); fix the server's `inputSchema` |
| A server omitting `resultType`, `ttlMs` or `cacheScope` misbehaved on the 2026-07-28 protocol | Fixed in 2.1.302; on an older client, have the server send them |
| Server instructions missing from the context budget | `/context` shows MCP server instructions as their own row (2.1.283) |
| Image returned by a tool needed as a file | Images from MCP tools are also saved to a file (2.1.283) |
| Same remote server connected twice | Fixed for the same server spelled with different URLs (2.1.281) |
| Stateless remote server unusable after a brief 404 | Fixed; it recovers (2.1.283) |
| claude.ai connector ignores `MCP_CONNECT_TIMEOUT_MS` | Set `MCP_CONNECTION_NONBLOCKING=0` (2.1.281) |
| Server asks the user to open a URL | URL-mode elicitation, supported on 2026-07-28 protocol connections (2.1.281) and on 2025-11-25 servers (2.1.287) |
| Server logs `NoBackChannelError` for `elicitation/create` | It calls `ctx.elicit` on a 2026-07-28 connection, which has no server-to-client requests. Fix the server with a resolver (`mcp-server-authoring`), or set `MCP_PROTOCOL_NEGOTIATION=legacy` until then |
| A tool that asks for confirmation always reports "cancelled" under `claude -p` | Headless runs cancel elicitation unless an `Elicitation` hook answers it (checked with 2.1.358) |
| A server's prompt never gets used by Claude | Prompts are commands for the user; the model is not shown them. The server needs a skill or `instructions=` (`mcp-server-authoring`) |
| A server's skills are missing | Needs Claude Code 2.1.331+ and a server on protocol 2026-07-28; never in `claude -p`, GitHub Actions or the Agent SDK; Team and Enterprise plans must turn them on until the default changes on 2027-01-21. Models and sessions: [where MCP skills are supported](https://code.claude.com/docs/en/mcp#where-mcp-skills-are-supported) |
| Progress lost on a backgrounded tool call | Progress notifications are now kept (2.1.283) |
| Stdio server process left behind at exit | Servers still starting at session end are cleaned up (2.1.283) |
| HTTP tool call not retried after a dropped connection | Retried only when the tool is read-only or idempotent (2.1.307); mark such tools so in the server |
| A `setMcpServers` or cloud-session server replaced by one from the user's settings | Fixed: a same-named server in the user's own settings no longer overrides it (2.1.305) |
| A managed server the `allowedMcpServers` list used to block now loads | Behaviour change (2.1.305): `allowedMcpServers` no longer filters `managed-mcp.json` stdio servers that use `${VAR}` only in `env`; list the server in `deniedMcpServers` to keep it off |
| Claude repeats a call after a non-interactive elicitation timed out | Since 2.1.310 the timeout result tells Claude not to repeat the call |
| A server that also works signed out stops working when its stored sign-in expires | Since 2.1.314 it is used signed out instead; `claude mcp logout` no longer reports false success |
| `claude mcp add`/`remove` run below the repo root edits the wrong project entry | Fixed in 2.1.311 |
| Interrupt does not take effect while an MCP resource read is pending | Fixed in 2.1.311 |
| A subagent cannot see tools from a server that connected after it started | Fixed in 2.1.311 |
| A long-running MCP task call returns at once and reports later | MCP tasks in the terminal move to the background immediately (2.1.319). `CLAUDE_CODE_DISABLE_MCP_TASK_BACKGROUND` waits inside the tool call instead; `CLAUDE_CODE_DISABLE_MCP_TASKS=1` turns MCP tasks off. They work without feature flags on Bedrock, Vertex, Foundry and gateways |
| A stdio server on the older handshake will not connect | Fixed in 2.1.319. A stdio server that dies within 3 s is pinned to the legacy handshake for 7 days (2.1.318) |
| Concurrent `claude mcp add`/`remove` lose an entry | They take the config lock since 2.1.318 |
| A call made before the tool loaded fails with no hint | Since 2.1.318 it returns the tool's input schema. A server showing connected with no tools after reconnect is fixed (2.1.321) |
| OAuth refresh token sent to another host after a redirect | Security fix in 2.1.321 |
| The tool that finishes a server sign-in prompts even in bypass or auto mode | It always asks since 2.1.323; in `dontAsk`, sign in through `/mcp` |
| A background MCP task's question vanished after Esc | Since 2.1.325 Esc means "answer later": the question stays in `/tasks`, and Claude is told when a task waits for input |
| Some of a server's tools are missing with no error | The API rejected their input schemas; `/mcp` shows how many were dropped (2.1.323) |
| A token ends up in shell history from `claude mcp add-json` | Since 2.1.327, `claude mcp add-json <name> -` reads the server JSON from stdin. Not available inside a session |
| `claude mcp add`/`remove --scope project` dropped other top-level `.mcp.json` keys | Fixed in 2.1.327. `--scope project` now stops instead of overwriting when `.mcp.json` lists servers at the top level with no `mcpServers` key |
| A `managed-mcp.json` added mid-session applies only partly | It may apply only at the next check (2.1.326); restart open sessions. A failed `headersHelper` no longer drops the server from other sessions, and a broken `.mcp.json` error gives the line and column (2.1.326) |
| A server's skills appear in the `/` menu as `server:skill` | Skills served by MCP servers (beta, 2.1.332). Do not name a server after a plugin whose skills it would then shadow in a reader's eyes; `anthropic-skills` stays reserved |
| An SSE server hangs or refuses every call after its stream reconnects on a new endpoint | Fixed in 2.1.331/2.1.332, as are a local server flooding stdout freezing the terminal, task IDs up to 1,024 characters failing, and malformed replies hanging a call for 30 minutes |
| `/mcp reconnect all` or `/mcp disable all` reports more servers than are on | It counted built-in servers that are not turned on; fixed in 2.1.332 |
| An unknown `easel` server appears, or an allow/deny list warns about it | `easel` is a built-in chart MCP server (2.1.330). A list that excludes it no longer warns at every start, and it stays blocked |

### SDK MCP server race condition (2.1.49/2.1.50)

When using `claude-agent-sdk` 0.1.39 with MCP servers, a known race condition in
SDK-based MCP servers causes `CLIConnectionError: ProcessTransport is not ready
for writing`. Workaround: use pre-computed context or static stdio servers
instead of SDK MCP servers.

Since 2.1.274, a `"type": "sdk"` entry in `.mcp.json`, settings, a plugin or an agent file is skipped with a warning (only an SDK host application can register in-process servers), and Bedrock, Vertex, Foundry and telemetry-disabled installs use the v2 MCP client with direct HTTP servers. The v1 client was removed in 2.1.323: `MCP_SDK_GENERATION=v1` now runs the v2 client in a compatibility mode and no longer opts out, so `MCP_PROTOCOL_NEGOTIATION=legacy` is the remaining opt-out.

## Stale cached git source

A server registered from a **git URL** rather than a published package serves a
**cached commit**, so an upstream fix never arrives:

```jsonc
"my-server": {
  "command": "uvx",
  "args": ["--from", "git+https://github.com/<owner>/<repo>.git", "<pkg>"]
}
```

`uvx` resolves the ref to a commit **once**, builds it, and caches by that
commit. Later spawns reuse the build and do **not** re-fetch the branch head. So
after a fix merges to the server's `main`, every client keeps running the old
code — and the symptom is misattributed: you restart the client, the bug
persists, and you suspect the fix, the registration, or the environment.

**Confirm** by comparing the cached checkout's commit against upstream:

```sh
find "$(uv cache dir)/git-v0/checkouts" -mindepth 2 -maxdepth 2 -type d   # .../<repo-hash>/<short-commit>
git ls-remote https://github.com/<owner>/<repo>.git refs/heads/main
```

A cached `<commit>` that is not the current head is the confirmation.

**Fix** — refresh, then restart the client so it re-spawns from the new build:

```sh
uvx --refresh --from git+https://github.com/<owner>/<repo>.git <pkg> </dev/null
```

`</dev/null` feeds EOF so a **stdio** server exits after building instead of
hanging for requests; the rebuild happens during resolve, so the cache is warm
even if the process is then killed.

**Durable fix — publish and pin.** This footgun exists *only* for an unpinned
git source. Once the server is on PyPI, register it as `uvx <pkg>` (or
`uvx <pkg>@<version>`): a version bump re-resolves cleanly and there is no
cached-head-went-stale failure at all. Prefer the `git+` form only as an interim
before the first publish. PAL now ships on PyPI, and the repo baseline policy
registers it as `uvx palaver-mcp-server@latest`
([`plugins/configure-plugin/policy/repo-baseline.json`](https://github.com/laurigates/claude-plugins/blob/main/plugins/configure-plugin/policy/repo-baseline.json),
`mcpServers`).

## Configuration patterns

### Project-scoped (recommended)

Store in `.mcp.json` at project root. Add to `.gitignore` for personal configs
or track for team configs.

The baseline server set, and the exact form of each entry, lives in the
`mcpServers` key of the repo baseline policy,
[`plugins/configure-plugin/policy/repo-baseline.json`](https://github.com/laurigates/claude-plugins/blob/main/plugins/configure-plugin/policy/repo-baseline.json).
`configure-plugin:configure-mcp` writes those entries into a project's
`.mcp.json`; copy from the policy rather than from an example here.

### User-scoped (personal)

For servers available everywhere, register them with the CLI:

```bash
claude mcp add --scope user my-personal-tool -- npx -y my-personal-mcp
```

The entry lands in the top-level `mcpServers` of `~/.claude.json`.
`~/.claude/settings.json` does not hold MCP servers. Without `--scope`, the
server is added at local scope: only you, only in the current project.

### Plugin-scoped

Plugins can declare MCP servers in `plugin.json`:

```json
{
  "mcpServers": {
    "plugin-api": {
      "command": "${CLAUDE_PLUGIN_ROOT}/servers/api-server",
      "args": ["--port", "8080"]
    }
  }
}
```

Or via external file: `"mcpServers": "./.mcp.json"`
