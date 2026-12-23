# MCP Server Authoring — Reference

Deeper reference for the ordered build path in [SKILL.md](SKILL.md). Loaded on
demand; the SKILL body holds the procedure and the *why*.

## Primitives in full

| Primitive | Decorator | Use for | Notes |
|-----------|-----------|---------|-------|
| **Tool** | `@mcp.tool()` | Actions with side effects / computation the model invokes | Type hints define the input schema; the docstring is the description the model reads |
| **Resource** | `@mcp.resource("scheme://{id}")` | Read-only data the client can fetch by URI | Path params map to function args; the URI template is the addressing scheme |
| **Prompt** | `@mcp.prompt()` | Reusable prompt templates the client can surface | Returns a string or a list of messages |

Design rules that apply to every primitive:

- **Type hints are the contract.** Annotate every parameter and the return — the
  SDK derives the JSON schema from them. Prefer precise types (`Literal`, enums,
  `pydantic` models) over bare `dict`/`Any`.
- **Docstrings are user-facing.** The whole docstring becomes the description the
  model selects on; open it with intent, not implementation.
- **Fail loudly.** Raise `ToolError` on bad input rather than returning a sentinel
  the model has to interpret. SDK 2.x reports an unexpected exception as
  `Error executing tool <name>` with its message removed; standalone `fastmcp`
  passes the message through.

## Official SDK vs standalone FastMCP

| Package | Import | When |
|---------|--------|------|
| Official SDK 2.x (`mcp[cli]>=2,<3`) | `from mcp.server.mcpserver import Context, MCPServer` | Default — inspector launcher (`mcp dev`), one dependency |
| Official SDK 1.x (`mcp[cli]>=1,<2`) | `from mcp.server.fastmcp import Context, FastMCP` | An existing server that has not been ported |
| Standalone (`fastmcp`) | `from fastmcp import Context, FastMCP` | When you need a standalone-only feature |

All three share the decorators (`@mcp.tool()`, `@mcp.resource()`,
`@mcp.prompt()`) and `mcp.run()`. SDK 2.0 renamed `FastMCP` to `MCPServer` and
`mcp.server.fastmcp.*` to `mcp.server.mcpserver.*`; constructor arguments and
transport settings moved too, so port with the
[migration guide](https://py.sdk.modelcontextprotocol.io/v2/migration/). Pin one
package and its major in `pyproject.toml`; mixing them in one project is a source
of confusing import errors.

## Transport & registration

| Transport | When | Run | Notes |
|-----------|------|-----|-------|
| **stdio** | Local servers the client launches as a subprocess | `mcp.run()` / `mcp.run(transport="stdio")` | No network, no auth, no port; the client owns the lifecycle |
| **streamable-http** | Remote / shared servers over HTTP | `mcp.run(transport="streamable-http")` | Pulls in auth, a bound port, and deployment; use only when the server must be shared |

Consumer-side registration of a stdio server (`.mcp.json`):

```json
{
  "mcpServers": {
    "my-server": {
      "command": "fnox",
      "args": ["exec", "--only", "MY_API_TOKEN", "--replace", "--", "uvx", "my-server"]
    }
  }
}
```

Never hardcode secrets. Read them from the environment in the server, and let
the consumer inject them: the example wraps the server command in a secret
manager (fnox here; `op run --` works the same way), so only this server sees
the token. A `"env": { "MY_API_TOKEN": "${MY_API_TOKEN}" }` reference expands
only variables already exported in Claude Code's environment, which suits CI
and cloud sessions. The consumer side is covered by
`agent-patterns-plugin:mcp-management`.

## Toolchain rationale

A common, well-supported Python toolchain for a server:

| Concern | Tool | Command | Why |
|---------|------|---------|-----|
| Deps / venv | `uv` + `pyproject.toml` + `uv.lock` | `uv sync --group dev` | Reproducible, fast; lockfile pins the exact tree |
| Lint + format | `ruff` | `uv run ruff check . && uv run ruff format .` | One tool for both, fast enough for pre-commit |
| Type check | `ty` (or `mypy`) | `uv run ty check .` | Type hints are already the tool schema — check them |
| Tests | `pytest` | `uv run pytest -m "not integration"` | Marker split keeps the fast gate deterministic |
| Release | release-please | automated on push to `main` | Conventional commits drive version + changelog |

**Integration marker convention**: tests that hit a live backend (a real API, a
database, a local model) are marked `integration` and excluded from the fast
quality gate so the inner loop stays deterministic. Run them explicitly with
`uv run pytest -m integration` in CI or before a release.

## Inspecting a server

```bash
uv run mcp dev src/my_server/__init__.py   # launch the SDK inspector UI
```

The inspector lists every registered tool/resource/prompt with its derived
schema, so you can confirm the model sees what you intended before wiring the
server into a client. It runs through `npx`, so it needs Node. A parameter that
shows as a plain string although the tool expects something else is the signature
of a missing type annotation.

## Packaging & distribution

- The `uv init --package` layout produces a `[project.scripts]` console-script
  entrypoint. Keep `main()` as the entrypoint target so `uvx <server>` and the
  `.mcp.json` `command` resolve the same way.
- Publish to PyPI (or an index) if the server is meant to be installed by name;
  otherwise a `uvx --from git+https://... my-server` reference works for a
  git-hosted server.
- Ship a `README.md` documenting the required env vars and the `.mcp.json`
  snippet a consumer pastes — that snippet is the server's real public API.
