# MCP Server Authoring — Confirming Writes

Open when a tool changes something the user would want to see first: a price, a
record, a deployment, a delete. Two patterns, both built from plain tools, so
they work in every client.

| Pattern | What it guarantees | Use when |
|---|---|---|
| Preview and apply | The write is exactly what was previewed, and nothing changed in between | Every write worth checking |
| Human approval | A person said yes, on a channel the model cannot reach | Irreversible or outward-facing writes |

The preview token does not prove that a person looked: the model can call both
tools in a row. When a person must agree, add the second pattern.

## Preview and apply

`preview_*` returns the old and new values and a one-time token. `apply_*` takes
**only the token**, so the model cannot preview one change and apply another.

```python
# src/my_server/prices.py: plain, tested module
import secrets
import time

from mcp.server.mcpserver.exceptions import ToolError

TOKEN_TTL_S = 600
PRICES = {"tea": 300}  # stands in for the real store
_previews: dict[str, dict] = {}


def preview(item_id: str, new_price: int) -> dict:
    if item_id not in PRICES:
        raise ToolError(f"unknown item {item_id!r}; call list_item_ids for valid ids")
    now = time.monotonic()
    for old in [t for t, change in _previews.items() if change["expires"] < now]:
        del _previews[old]
    token = secrets.token_urlsafe(16)
    _previews[token] = {
        "item_id": item_id,
        "old": PRICES[item_id],
        "new": new_price,
        "expires": now + TOKEN_TTL_S,
    }
    return {"item_id": item_id, "old": PRICES[item_id], "new": new_price, "token": token}


def apply(token: str) -> dict:
    change = _previews.pop(token, None)  # one use, also when the checks below refuse it
    if change is None or time.monotonic() > change["expires"]:
        raise ToolError("unknown, used or expired token; preview the change again")
    if PRICES.get(change["item_id"]) != change["old"]:
        raise ToolError("the price changed after the preview; preview the change again")
    PRICES[change["item_id"]] = change["new"]
    return {"item_id": change["item_id"], "old": change["old"], "new": change["new"]}
```

```python
# src/my_server/__init__.py
from mcp.types import ToolAnnotations

from my_server import prices


@mcp.tool(annotations=ToolAnnotations(read_only_hint=True))
def preview_price_change(item_id: str, new_price: int) -> dict:
    """Show the old and new price and return a token for apply_price_change.

    Changes nothing. Show the result to the user before applying it.
    """
    return prices.preview(item_id, new_price)


@mcp.tool(annotations=ToolAnnotations(read_only_hint=False, destructive_hint=True))
def apply_price_change(token: str) -> dict:
    """Apply a previewed price change. Needs the token from preview_price_change."""
    return prices.apply(token)
```

- **Make the comparison and the write one operation in a real store**:
  `UPDATE … WHERE id = ? AND price = ?`, an `If-Match` header, or a transaction.
  A separate read and write leaves a gap for a second writer.
- **Tokens in memory live as long as the process.** That suits stdio. An HTTP
  server with several workers needs a shared store.
- **Test the refusals**, not only the success: missing, reused, expired and stale
  tokens each raise and leave the store unchanged.

## Human approval with a timeout

One tool sends the request to a person and returns an approval id. A second tool
waits for the answer. The wait **fails closed**: no answer means no write, the
request is withdrawn, and the result says so.

```python
# src/my_server/approvals.py
import asyncio
import secrets
from collections.abc import Awaitable, Callable

from mcp.server.mcpserver.exceptions import ToolError

REQUEST_TTL_S = 600  # withdraws a request that no tool call waits for
_pending: dict[str, tuple[asyncio.Future[bool], asyncio.TimerHandle]] = {}


async def request(summary: str, notify: Callable[[str, str], Awaitable[None]]) -> str:
    approval_id = secrets.token_urlsafe(16)
    loop = asyncio.get_running_loop()
    timer = loop.call_later(REQUEST_TTL_S, _pending.pop, approval_id, None)
    _pending[approval_id] = (loop.create_future(), timer)
    try:
        await notify(approval_id, summary)  # chat bot, email link, web page
    except BaseException:
        _pending.pop(approval_id, None)
        raise
    return approval_id


def answer(approval_id: str, approved: bool) -> bool:
    """Called by the channel's own handler, on the server's event loop. NEVER a tool."""
    entry = _pending.get(approval_id)
    if entry is None or entry[0].done():
        return False  # withdrawn or already answered: tell the person so
    entry[0].set_result(approved)
    return True


async def wait(approval_id: str, timeout_s: float) -> None:
    """Return when approved; raise in every other case."""
    entry = _pending.get(approval_id)
    if entry is None:
        raise ToolError("unknown or withdrawn approval; nothing was changed")
    future, timer = entry
    timer.cancel()  # from here timeout_s decides
    try:
        approved = await asyncio.wait_for(future, timeout_s)
    except TimeoutError:
        raise ToolError(
            f"no answer in {timeout_s:g} s: nothing was changed and the request was "
            "withdrawn. Report this to the user; do not retry on your own."
        ) from None
    finally:
        _pending.pop(approval_id, None)
    if not approved:
        raise ToolError("the user declined; nothing was changed")
```

The tool that waits also does the write, in the same call:

```python
from mcp.server.mcpserver.exceptions import ToolError

from my_server import approvals

awaiting_approval: dict[str, str] = {}  # approval id -> preview token


@mcp.tool(annotations=ToolAnnotations(read_only_hint=False, destructive_hint=False))
async def request_price_approval(item_id: str, new_price: int) -> dict:
    """Ask the user to approve a price change. Returns an id for wait_and_apply."""
    change = prices.preview(item_id, new_price)
    summary = f"{item_id}: {change['old']} -> {change['new']}"
    approval_id = await approvals.request(summary, send_to_user)  # your channel
    awaiting_approval[approval_id] = change["token"]
    return {"approval_id": approval_id, "summary": summary}


@mcp.tool(annotations=ToolAnnotations(read_only_hint=False, destructive_hint=True))
async def wait_and_apply(approval_id: str) -> dict:
    """Wait up to 4 minutes for the user's answer, then apply the approved change."""
    token = awaiting_approval.pop(approval_id, None)
    if token is None:
        # A repeated call lands here too, while the first still waits or has written.
        raise ToolError("unknown or already used approval id; read the current price first")
    await approvals.wait(approval_id, timeout_s=240)
    return prices.apply(token)
```

- **No tool may answer the request.** An `approve` tool, or an approval id that a
  tool accepts as proof, lets the model approve itself.
- **The channel identifies the person** (chat user id, signed-in session). The
  model knows the approval id, so a link that approves by id alone can be opened
  with `curl`.
- **The server ties the approval to the change.** The requesting tool stores the
  preview token under the approval id, and the summary the person reads comes
  from the preview, not from text the model wrote.
- **`apply_price_change` must not be a way around it.** When approval is
  required, do not register the plain apply tool.
- **Keep the timeout under the client's own limit** (Claude Code drops an idle HTTP
  call after 5 minutes), and report progress when the wait must be longer
  ([progress-reporting.md](progress-reporting.md)).
- **A lost connection does not always stop the wait.** On protocol 2025-11-25 a
  server can go on waiting after an HTTP client is gone, and a later yes still
  writes. So a repeated call must not claim that nothing changed: send the model
  to read the current value.
- **A late answer changes nothing.** `answer` returns `False` once the request is
  withdrawn, so the channel can tell the person that it expired.
- **`True` from `answer` means recorded, not applied.** The write can still be
  refused, for example when the price changed. Tell the person the final result
  from the tool that writes.
- **Expire what is never used.** `awaiting_approval` keeps an id whose tool call
  never comes; on a long-lived server give that store a TTL too.

## Client features go on top, never underneath

**Elicitation** asks the user inside the tool call. Use it as a nicer path, not as
the gate, because the answer depends on the client:

| Client | Form elicitation |
|---|---|
| Claude Code, interactive | Opens a dialog |
| Claude Code, `claude -p` | Cancelled, unless an `Elicitation` hook answers it |
| A client without the capability | The request fails |

The `claude -p` row was checked against Claude Code 2.1.358 with SDK 2.4.1: the
server received `cancel` on protocol revisions 2025-11-25 and 2026-07-28. Treat
everything except an accepted form with an explicit yes as a refusal.

With SDK 2.x, ask through a resolver (`Annotated[ElicitationResult[Confirm],
Resolve(fn)]`). `await ctx.elicit(...)` is a request from server to client, which
revision 2026-07-28 does not have, so there it raises `NoBackChannelError`.
Pattern: [SDK elicitation guide](https://py.sdk.modelcontextprotocol.io/v2/handlers/elicitation/).

**Claude Code's own prompt** can be forced per tool with
`@mcp.tool(meta={"anthropic/requiresUserInteraction": True})`. It then prompts on
every call in every permission mode, and `claude -p` denies the call. Other
clients ignore the key, so it too is an addition to the server-side check.
