---
name: mcp-server-authoring
description: MCPServer/FastMCP authoring for Python MCP servers — tools, resources, prompts, TDD, release-please. Use when building or extending an MCP server, adding a tool/resource, or scaffolding a new server.
user-invocable: false
allowed-tools: Read, Write, Edit, Grep, Glob, Bash(uv *), Bash(pytest *)
created: 2026-06-17
modified: 2026-12-24
reviewed: 2026-12-24
---

# MCP Server Authoring

Producer-side patterns for **building** a Python Model Context Protocol server
with the official SDK's `MCPServer` (named `FastMCP` before SDK 2.0) or the
standalone `fastmcp` package. Applies
to any Python MCP server you own — the guidance is portfolio-independent.

For *consuming* / installing servers into a project, this is the wrong skill —
see the table below.

## When to Use This Skill

| Use this skill when... | Use a different skill when... |
|------------------------|-------------------------------|
| Building or scaffolding a new MCP server | Installing an existing server into `.mcp.json` → `agent-patterns-plugin:mcp-management` |
| Adding a tool / resource / prompt to a server | Running MCP compliance checks on a project → `configure-plugin:configure-mcp` |
| Wiring a server's tests, lint, release-please | An agent calls 50+ MCP tools and needs the code-execution pattern → `agent-patterns-plugin:mcp-code-execution` |
| Choosing transport (stdio vs HTTP) for a server you own | Managing OAuth for a remote server you consume → `mcp-management` |

## The Build Path

Build a server in this order. Each step's *why* is the load-bearing part — it is
what lets you generalize past the example.

### Step 1 — Scaffold the project

```bash
uv init --package my-server && cd my-server
uv add "mcp[cli]>=2,<3"    # official SDK; or `uv add fastmcp` for the standalone package
uv add --group dev pytest ruff ty
```

**Why `uv init --package`**: it lays down a `src/` package + `pyproject.toml`
with a console-script entrypoint, so the server installs as a real command
(`uvx my-server`) rather than a loose script. That is what a consumer's
`.mcp.json` will invoke.

**Why one dependency choice up front**: the high-level API ships two ways — in the
official `mcp` SDK (`from mcp.server.mcpserver import MCPServer`) and as the
standalone `fastmcp` package (`from fastmcp import FastMCP`). They share the
decorators this skill uses; pick one and pin its major version, because the import
path moves between majors. Prefer the official SDK unless you need a
standalone-only feature.

**An existing server on SDK 1.x** imports `FastMCP` from `mcp.server.fastmcp`.
That module is gone in 2.x (`ModuleNotFoundError`), so an unpinned `mcp`
dependency breaks at the next lock. Keep it on `mcp[cli]>=1,<2`, or port it with
the [migration guide](https://py.sdk.modelcontextprotocol.io/v2/migration/).

### Step 2 — Write the entrypoint as a thin shim

```python
# src/my_server/__init__.py
from mcp.server.mcpserver import MCPServer

mcp = MCPServer(
    "my-server",  # the name surfaced to the client
    instructions=(
        "Product catalog. Search here for item ids, prices and stock. "
        "Call list_item_ids before any tool that takes an item id. "
        "Ask the user before the first write in a session."
    ),
)

def main() -> None:
    mcp.run()  # defaults to stdio transport
```

**Why a thin shim**: the `MCPServer` instance + `mcp.run()` is the MCP *boundary*,
not where logic lives. Keep business logic in plain, separately-tested modules
the tools call. Decorators that accrete logic become untestable — you end up
needing a live MCP client to exercise a pure computation.

**Why `instructions=`**: it carries the rules that span tools (what the server is
for, call order, when to ask the user), which no single tool description can.
Clients that defer tool schemas load it at session start, so it also decides
whether the model looks for your tools at all. Put the important part first:
Claude Code cuts it at 4,096 characters (2,048 before 2.1.296).

### Step 3 — Add a tool

A tool is an action or computation the model invokes. Write it as a typed,
docstringed plain function, then decorate it:

```python
from mcp.types import ToolAnnotations

from my_server.catalog import list_items  # plain, tested module

@mcp.tool(annotations=ToolAnnotations(read_only_hint=True))
def list_catalog(active_only: bool = True) -> list[dict]:
    """List catalog items, only the active ones by default.

    Not for stock levels: use get_stock.
    """
    return list_items(active_only=active_only)
```

**Why type hints are the contract**: the SDK derives the tool's JSON input schema
from the annotations. Precise types (`Literal`, enums, `pydantic` models) give the
model a schema it can fill correctly; a bare `dict`/`Any` gives it nothing to
validate against, and an unannotated parameter is published as a string.

**Why the docstring is user-facing**: the whole docstring becomes the description
the model reads when *selecting* the tool. Open with the intent ("List catalog
items"), say when *not* to use the tool and what to use instead, and keep
implementation notes in comments.

**Why annotations**: they let a client tell a lookup from a delete. Set them on
every tool: unset, the spec reads a tool as destructive, but Claude Code reads an
`always_ask` tool as not destructive.

| Annotation | Set it when the tool | Claude Code uses it to |
|---|---|---|
| `read_only_hint=True` | Changes nothing | Run calls in parallel, repeat a call after a lost connection |
| `destructive_hint=True` / `False` | May overwrite or delete / only adds | Send an `always_ask` tool's call to the Agent SDK callback instead of letting auto mode approve it (`True`) |
| `idempotent_hint=True` | Can be called twice with the same arguments safely | Repeat a call after a lost connection |

Annotations are hints that a client may ignore. A write that needs a check gets it
on the server: a `preview_*` tool returns the change and a token, and `apply_*`
refuses without it ([references/write-confirmation.md](references/write-confirmation.md)).

**Why a `list_*` tool for every name the model would guess**: a guessed category
or id that matches nothing returns an empty result, which reads as "there are
none". Offer the valid values as a tool, and refuse an unknown name instead of
returning zero rows.

**Why a large result is not returned whole**: it fills the model's context, and
clients cut it or move it to a file (Claude Code: over 25,000 tokens or 50,000
characters). Return a summary with an id and a tool that narrows it, or a
`ResourceLink` to the full data
([REFERENCE.md](REFERENCE.md#large-results)).

**Why you fail loudly**: raise `ToolError` with a message the model can act on.
Returning a sentinel (`None`, `{"error": ...}`) forces the model to interpret an
ad-hoc convention instead of seeing a clean error.

```python
from mcp.server.mcpserver.exceptions import ToolError  # standalone: fastmcp.exceptions

raise ToolError(f"unknown category {name!r}; use one of {sorted(CATEGORIES)}")
```

Name what to correct and where to find it, so the next call can succeed.
SDK 2.x hides the text of an unexpected exception: the model sees only
`Error executing tool <name>`, so a `ValueError` message never reaches it.

### Step 4 — Add resources and prompts (when they fit)

| Primitive | Decorator | Use for |
|-----------|-----------|---------|
| **Resource** | `@mcp.resource("scheme://{id}")` | Read-only data the client fetches by URI; path params map to function args |
| **Prompt** | `@mcp.prompt()` | Reusable prompt templates the client surfaces; returns a string or message list |

```python
@mcp.resource("item://{item_id}")
def get_item(item_id: str) -> dict:
    """Fetch one catalog item by id."""
    return load_item(item_id)
```

**Why the split matters**: a *tool* is a verb the model calls to act; a *resource*
is a noun the client reads by URI without model action. Modeling read-only data as
a resource keeps it out of the tool-selection surface, so the model isn't offered a
"tool" whose only job is to fetch. See `REFERENCE.md` for the full primitive table.

### Step 5 — Test the function, not the decorator (TDD)

RED → GREEN → REFACTOR against the underlying function:

```python
# tests/test_catalog.py
from my_server import catalog
from my_server.catalog import list_items

def test_list_catalog_filters_inactive(monkeypatch):
    rows = [{"id": 1, "active": True}, {"id": 2, "active": False}]
    monkeypatch.setattr(catalog, "load_rows", lambda: rows)  # the module's data source
    assert [i["id"] for i in list_items(active_only=True)] == [1]
```

1. Write the failing test against the plain function.
2. Implement the minimum logic; decorate it with `@mcp.tool()`.
3. Refactor while green.

**Why test the plain function**: the decorator is a thin registration wrapper —
exercising it needs an MCP client session and tests the SDK, not your logic. Testing
the underlying function is fast and deterministic. Reserve a single
`integration`-marked end-to-end test for the live-backend path (a real API,
Ollama, a database), and exclude it from the fast quality gate. Register the
marker in `pyproject.toml`, or pytest warns about it on every run:

```toml
[tool.pytest.ini_options]
markers = ["integration: needs a live backend"]
```

### Step 6 — Wire lint, types, and release

| Concern | Tool | Command |
|---------|------|---------|
| Deps / venv | `uv` + `pyproject.toml` + `uv.lock` | `uv sync --group dev` |
| Lint + format | `ruff` | `uv run ruff check . && uv run ruff format .` |
| Type check | `ty` (or `mypy`) | `uv run ty check .` |
| Tests | `pytest` | `uv run pytest -m "not integration"` |
| Release | release-please (conventional commits) | automated on push to `main` |

**Why conventional commits**: they drive release-please's version bumps —
`feat:` minor, `fix:` patch, `feat!:` major. Hand-editing `CHANGELOG.md` or the
`version` field fights the automation; let the commit history be the source of
truth.

### Step 7 — Report progress from any tool that can run long

A tool that can run long takes a `Context` and calls `ctx.report_progress`. Pattern, idle-timeout reason, client rendering: [references/progress-reporting.md](references/progress-reporting.md).

### Step 8 — Choose transport before you ship

| Transport | When | Run |
|-----------|------|-----|
| **stdio** | Local servers the client launches as a subprocess | `mcp.run()` or `mcp.run(transport="stdio")` |
| **HTTP** | Remote / shared servers reachable over the network | `mcp.run(transport="streamable-http")` |

**Why stdio is the default**: a locally-launched server needs no network, no auth,
and no port — the client owns its lifecycle over stdin/stdout. Reach for HTTP only
when the server must be *shared* (multiple clients, a remote host), which then pulls
in auth and deployment concerns stdio avoids. Consumers register a stdio server in
`.mcp.json` with `command` + `args` and `${VAR}` env references (never hardcoded
secrets) — see `mcp-management` for the consumer side.

## Shipping Checklist

Before a server is done, confirm each — the failure mode after each is what it
guards against:

- [ ] Entrypoint is a console script (`uvx <server>` runs it) — else a consumer's `.mcp.json` can't launch it.
- [ ] Every tool parameter and return is type-annotated — else the published schema calls every parameter a string.
- [ ] Every tool's docstring opens with intent and says when not to use it — else tool selection degrades.
- [ ] Every tool sets `ToolAnnotations` (`read_only_hint`, or `destructive_hint` and `idempotent_hint`) — else a client cannot tell a lookup from a delete.
- [ ] Writes worth checking go through a `preview_*` / `apply_*` token pair, and approval waits fail closed — else the only gate is a client feature that may be missing ([references/write-confirmation.md](references/write-confirmation.md)).
- [ ] `instructions=` states what the server is for and the rules that span tools — else no tool description can carry them.
- [ ] Every name a tool takes can be listed, and an unknown one is refused — else a wrong guess reads as "no results".
- [ ] Large results return an id or `ResourceLink` plus a narrowing tool — else the client truncates them.
- [ ] Tools raise `ToolError` on bad input (no sentinel returns, no bare `ValueError`) — else the model gets ambiguous data or a masked error.
- [ ] Unit tests cover the plain functions; the live-backend path is a single `integration`-marked test — else the fast gate is slow and flaky.
- [ ] `uv run ruff check . && uv run pytest -m "not integration"` is green — the fast quality gate.
- [ ] Any tool that can run long calls `ctx.report_progress` — else the client shows a silent spinner and may abort the call on its idle timeout.
- [ ] Cost/telemetry the agent should see (tokens, duration) is in the tool *result*, not only the progress message — progress never reaches the model.
- [ ] Transport chosen deliberately (stdio unless the server must be shared).

For the full primitive/transport reference, packaging, and the SDK inspector, see
[REFERENCE.md](REFERENCE.md).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Fast quality gate | `uv run ruff check . && uv run pytest -m "not integration" -q` |
| Single tool's tests | `uv run pytest tests/test_<tool>.py -q` |
| Fail fast | `uv run pytest -x -q -m "not integration"` |
| Inspect a server's tools | `uv run mcp dev src/my_server/__init__.py` (needs Node: runs the inspector through `npx`) |

## Quick Reference

| Need | Pattern |
|------|---------|
| New action tool | `@mcp.tool()` on a typed, docstringed function |
| Read-only data by URI | `@mcp.resource("scheme://{id}")` |
| Reusable prompt | `@mcp.prompt()` returning a string/message list |
| Local launch | `mcp.run()` (stdio default) |
| Remote launch | `mcp.run(transport="streamable-http")` |
| Input schema | Type hints on every parameter |
| Tool description | The docstring |
| Lookup or write | `@mcp.tool(annotations=ToolAnnotations(...))` |
| Rules across tools | `MCPServer(name, instructions="…")` |
| Checked write | `preview_*` + `apply_*(token)` |
| Error the model can read | `raise ToolError("…")` |

## Related

- `agent-patterns-plugin:mcp-management` — installing/configuring servers you *consume* (the inverse of this skill)
- `agent-patterns-plugin:mcp-code-execution` — the code-execution pattern when an agent drives many MCP tools
- `configure-plugin:configure-mcp` — project-level MCP compliance and `.mcp.json` setup
