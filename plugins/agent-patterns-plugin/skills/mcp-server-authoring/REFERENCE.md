# MCP Server Authoring — Reference

Deeper reference for the ordered build path in [SKILL.md](SKILL.md). Loaded on
demand; the SKILL body holds the procedure and the *why*.

## Primitives in full

| Primitive | Decorator | Use for | Notes |
|-----------|-----------|---------|-------|
| **Tool** | `@mcp.tool()` | Actions with side effects / computation the model invokes | Type hints define the input schema; the docstring is the description the model reads |
| **Resource** | `@mcp.resource("scheme://{id}")` | Read-only data the client can fetch by URI | Path params map to function args; the URI template is the addressing scheme |
| **Prompt** | `@mcp.prompt()` | Templates the *user* picks in the client | Returns a string or a list of messages. The model does not see it: [Prompt or skill](#prompt-or-skill) |
| **Skill** | `extensions=[Skills(path)]` | Workflow instructions the *model* picks by description | An MCP extension: [Prompt or skill](#prompt-or-skill) |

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

### Prompt or skill

In Claude Code a prompt is a command the user types (`/<server>:<prompt>`,
or `/mcp__<server>__<prompt>`). It is not in what the model is sent (checked with
2.1.358), so guidance the model should find by itself does not belong in one.

A server can deliver that guidance as a skill, through the
`io.modelcontextprotocol/skills` extension:

```python
from pathlib import Path

from mcp.extensions.skills.server import Skills  # needs mcp[skills], beta API in SDK 2.4

mcp = MCPServer("my-server", extensions=[Skills(Path(__file__).parent / "skills")])
```

Each folder under `skills/` holds a `SKILL.md`. What it depends on, per the
[Claude Code docs](https://code.claude.com/docs/en/mcp#use-skills-from-mcp-servers)
on 2026-12-24:

- Claude Code 2.1.331 or later, and a server on protocol revision 2026-07-28.
- Not in `claude -p`, GitHub Actions or the Agent SDK, and off for Team and
  Enterprise plans until the organization turns it on, or until the default
  changes on 2027-01-21. Models and sessions it needs:
  [where MCP skills are supported](https://code.claude.com/docs/en/mcp#where-mcp-skills-are-supported).
- `allowed-tools` and `!` commands in the skill do not work.

Because of those gaps, keep the rules the server cannot work without in
`instructions=` and the tool descriptions.

## Large results

```python
from mcp.types import ResourceLink, ToolAnnotations


@mcp.tool(annotations=ToolAnnotations(read_only_hint=True))
def run_report(month: str) -> dict:
    """Run the monthly sales report. Returns totals and an id for get_report_rows."""
    report = reports.run(month)
    return {"report_id": report.id, "rows": len(report.rows), "total": report.total}


@mcp.tool(annotations=ToolAnnotations(read_only_hint=True))
def get_report_rows(report_id: str, category: str, limit: int = 50) -> list[dict]:
    """Rows of one report for one category."""
    return reports.rows(report_id, category)[:limit]


@mcp.tool(annotations=ToolAnnotations(read_only_hint=True))
def export_report(report_id: str) -> ResourceLink:
    """Link to the whole report as CSV, for a client that can open resources."""
    return ResourceLink(name=report_id, uri=f"report://{report_id}", mime_type="text/csv")
```

The id and the narrowing tool work everywhere. A link needs a matching
`@mcp.resource("report://{report_id}")` and a client that reads resources, so
offer it beside the narrowing tool, not in its place.

For a tool whose output is large by nature (a schema, a file tree),
`@mcp.tool(meta={"anthropic/maxResultSizeChars": 200000})` raises Claude Code's
50,000-character limit for that tool, up to 500,000.

## Confirming writes

Preview/apply tokens, human approval with a timeout, and why elicitation is not a
gate: [references/write-confirmation.md](references/write-confirmation.md).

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
of confusing import errors. An unpinned `mcp` dependency on a 1.x server breaks at
the next lock: `mcp.server.fastmcp` is gone in 2.x (`ModuleNotFoundError`).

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
`uv run pytest -m integration` in CI or before a release. Register the marker in
`pyproject.toml`, or pytest warns about it on every run:

```toml
[tool.pytest.ini_options]
markers = ["integration: needs a live backend"]
```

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
