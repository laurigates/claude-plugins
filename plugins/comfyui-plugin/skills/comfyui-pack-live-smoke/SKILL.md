---
created: 2026-07-07
modified: 2026-12-23
reviewed: 2026-12-23
name: comfyui-pack-live-smoke
description: >-
  Live-smoke a ComfyUI pack in a running instance: browser-driven and headless API-driven checks catch frontend/backend bugs unit tests miss. Use when verifying a pack before opening a registry PR.
allowed-tools: Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/comfy_run.py *), Bash(curl *), Bash(comfy run *), Bash(python3 -m py_compile *), Bash(bun run build *), Read, Grep, Glob
---

# comfyui-pack-live-smoke

A ComfyUI pack's `just check` (pytest + vitest + tsc + build) can be fully
green while the pack is **broken in the running app**, because the two
halves are tested in isolation: pytest stubs `server`/`folder_paths`, vitest
only covers DOM-free pure helpers, and the modal DOM + the frontend↔backend
contract (route names, JSON shapes, **gating predicates**) are exercised by
*neither*. Stand the pack up in a real ComfyUI and click through it (or
drive it headlessly over the API) before opening the registry/gitops PR.
This is where bugs that ship green actually surface.

> Canonical break (`comfyui-touch-manager`, 2026-06): every gate green,
> jsdom modal mount green — yet live in the running app the **Install-from-URL
> button was disabled on the normal `127.0.0.1` setup**. The frontend gated
> on `config.allow_remote_install` *alone* (the non-loopback env override)
> while the backend `/install` gate actually permits the clone when
> `is_loopback || override`. The headline feature was dead in the common
> case; only a browser smoke caught it.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Verifying a pack end-to-end in a running ComfyUI instance before opening a PR | Writing the pack's code in the first place -> `comfyui-node-authoring` |
| Confirming an edited/built workflow JSON actually runs | Editing the workflow JSON itself -> `comfy-workflow-json` |

## Target host — `COMFYUI_HOST`

Every recipe below reads the target instance from the `COMFYUI_HOST`
environment variable, defaulting to `127.0.0.1:8188` (a local/CPU-fork
smoke). Set it in `.claude/settings.local.json`'s `env` block (gitignored,
per-machine) to point at a different install without hardcoding a host in
any command:

```json
{ "env": { "COMFYUI_HOST": "192.0.2.10:8188" } }
```

## Lesson 1: frontend gating must mirror the backend gate's *full* predicate

When the backend enforces a security/permission gate, the frontend's
show/enable/disable logic must replicate the **entire** predicate, not a
convenient sub-flag. Gating on a partial predicate silently disables a
feature in the case the backend would have allowed.

- Extract the predicate into a **pure, exported helper** and unit-test it
  (`installPermitted(config) => config.is_loopback || config.allow_remote_install`),
  rather than leaving it as inline DOM logic — inline gating is exactly
  what a pure-helper unit-test suite skips, so the bug ships green.
- The backend stays the real gate; the frontend mirror is UX only. Keep the
  helper's predicate textually aligned with the backend's `if not (...)`
  check.

## Browser-driven smoke (chrome-devtools MCP)

| Friction | Fix |
|---|---|
| `new_page`/`list_pages` fail: *"browser is already running for …/chrome-devtools-mcp/chrome-profile"* | A **stale automation Chrome** (a prior MCP session) holds the profile. It's the MCP's own profile (`--enable-automation`, `--remote-debugging-pipe`), not your real browser — `kill <parent-pid>` it, then re-`new_page`. |
| Clicking a ComfyUI **Vue dialog** button (confirm/cancel) via MCP `click` silently no-ops (dialog stays open) | The synthetic MCP click doesn't reach the Vue overlay handler. Use `evaluate_script` → `[...document.querySelectorAll("button")].find(b => b.textContent.trim() === "Confirm").click()` (a real in-page DOM click the handler catches). |
| Result **toasts** (`extensionManager.toast`, ~4 s `life`) vanish before you can assert | Don't assert on the transient toast. Assert on a **persistent** signal instead — an in-modal status banner, the re-rendered list, or the backend state via `curl`. |
| Backend behaviour without the whole UI | The pack's routes answer over plain HTTP: `curl -s http://$COMFYUI_HOST/api/<route>` isolates backend vs. frontend instantly. |

`resize_page` to a phone width (~390–500px) and re-open the modal to verify
the touch layout (tap-target size, full-width modal, no iOS zoom).

### Minimal browser-smoke recipe

1. Bring up a ComfyUI instance (CPU is fine for a fork: `python main.py
   --cpu`), or point at an existing one via `COMFYUI_HOST`.
2. Symlink the pack into `custom_nodes/`; `bun run build` so
   `web/dist/index.js` is current; hard-reload the browser after any
   frontend rebuild (no restart); **restart** the server after any backend
   `.py` change.
3. Click every tab/action; exercise the headline feature end-to-end (e.g.
   actually install from a GitHub URL and confirm the clone + restart
   prompt).
4. Clean up: remove any test-installed packs from `custom_nodes/`, stop the
   server.

### Scripted first load

Two traps a fresh, script-driven instance hits on first load, observed on
frontend 1.59.1 with ComfyUI `e9afbccc2` (2026-11). Reference implementation:
the touch-probe script (`probe.py`) in laurigates/comfyui-nodes#278.

| Trap | Fix |
|---|---|
| A fresh `--user-directory` opens a **Templates dialog** over an empty graph, so `app.graph._nodes` stays empty and a probe waiting for nodes times out | Press Escape, then `await app.loadGraphData()`. The default graph is a Z-Image workflow whose CLIPTextEncode textareas start off-screen (0x0 rects): centre the view on the node before measuring DOM widgets. The `--user-directory` path must already exist, or `main.py` exits with an argparse error |
| Settings applied in-page after load do not reach an extension's `setup()`: setting `KJNodes.perf.singleCanvasPan` via `extensionManager.setting.set` after load left that extension's hook uninstalled | POST the settings object to `/api/settings` before `page.goto`, as a real install would have it |

## Headless API-driven smoke

For verifying a workflow (or a backend node's registration/endpoints)
without opening a browser: the fastest check beyond JSON link-integrity
validation.

ComfyUI's `/api/prompt` endpoint does **not** accept the saved UI workflow
JSON. It wants the **API-format prompt**: `{node_id: {class_type, inputs}}`,
which the browser builds (`graphToPrompt`) before it POSTs. Two converters do
that without a browser:

| Converter | Use for |
|---|---|
| `comfy run --workflow wf.json --host <ip> --port 8188 --wait --timeout 600` (comfy-cli) | Any workflow, UI or API format, subgraphs and dynamic inputs included. Without `--wait` it returns once the prompt is queued; `--print-prompt` prints the converted prompt and runs nothing |
| the bundled `comfy_run.py` (stdlib only) | No comfy-cli on the machine, and a flat graph of classic inputs |

```sh
python3 ${CLAUDE_SKILL_DIR}/scripts/comfy_run.py --timeout 600 wf.json
```

`comfy_run.py` queues the workflow, polls `/api/history`, and prints the
output filenames or the `node_errors`. `--host` defaults to `COMFYUI_HOST`,
else `127.0.0.1:8188`. It exits 1 when any workflow is rejected, errors or
times out. It stops with a message instead of queueing wrong values when it
meets a subgraph or a dynamic input (gotcha 4). Core `SaveVideo` has one, so
most current template workflows need `comfy run`.

The service must be up: `curl -sf http://$COMFYUI_HOST/api/object_info
>/dev/null`. Use the `/api` prefix on every core route: ComfyUI logs a
deprecation warning for the unprefixed form and will remove it.

### Smoke a new node's registration + endpoints

```sh
python3 -m py_compile custom_nodes/<pack>/<name>.py     # syntax only, doesn't import standalone
# restart the service (systemd: sudo systemctl restart comfyui.service; else however yours restarts)
curl -s "http://${COMFYUI_HOST:-127.0.0.1:8188}/api/object_info/<NodeClassName>"   # verify registration
curl -s "http://${COMFYUI_HOST:-127.0.0.1:8188}/api/<your_endpoint>"            # smoke your routes
```

`from server import PromptServer` won't import standalone — the ComfyUI
runtime sets up `sys.path` and package import order specially, so a plain
local import test fails with a confusing `ModuleNotFoundError`. Restart +
`curl` is the reliable check.

### The conversion gotchas a naive UI→API converter gets wrong

1. **Values are saved twice.** Current frontends write the positional
   `widgets_values` and also `widgets_values_named`, and restore by name. Read
   the named value when it exists. For the positional walk, the input order is
   `input_order` in `/api/object_info/<Node>`, beside `input` (not inside it).
2. **Slots that are not inputs, inputs that have no slot.** A
   `seed`/`noise_seed` input, or one with `control_after_generate: true`, puts
   an **extra** entry in `widgets_values`: skip it or every later value shifts
   by one. A `forceInput` input is a socket only and has no entry.
3. **Bypassed (mode 4) passes through, muted (mode 2) does not.** Both are
   dropped from the API prompt. A bypassed node's output reconnects to its
   input at the same slot index when the types match, else to the first input
   of that type; resolve recursively. A muted node's consumers lose the input.
4. **Dynamic inputs expand.** `COMFY_DYNAMICCOMBO_V3`, `COMFY_AUTOGROW_V3` and
   `COMFY_DYNAMICGROUP_V3` inputs become several dotted keys (`format`,
   `format.codec`, `images.image0`). A converter that ignores them shifts the
   widgets after them, and `/api/prompt` can still **succeed** with those
   wrong values.
5. **A list value is wrapped** as `{"__value__": [...]}`, because a bare list
   reads as a `[node_id, slot]` link.

Connection inputs (`MODEL`, `CLIP`, `LATENT`, `CONDITIONING`, `IMAGE`,
`VAE`) become `[src_node_id_str, src_slot]`; everything else is a widget
value. A widget whose `inputs[]` entry has a non-null `link` is read from the
link, **not** from `widgets_values`, but keeps its positional slot.

### API endpoints used

| Call | Purpose |
|---|---|
| `GET /api/object_info` | per-node-type input schema (order, types, control flags) — drives the conversion |
| `POST /api/prompt` `{prompt: <api>}` | queue; returns `{prompt_id}`. HTTP 400 with `error` + `node_errors` on a bad graph |
| `GET /api/history/<prompt_id>` | poll; when the id appears, `status.status_str` is `success`/`error` and `outputs[*].images[]` lists `{filename, subfolder, type}` |

Poll `/api/history` with a short in-script `time.sleep` loop — not a shell
`sleep`-chain. Do **not** busy-poll `/api/queue`.

## When to skip

A pure refactor with no behaviour change and no frontend↔backend contract
touched, or the pack was already smoked this session at the same
`comfyui-frontend-package` version. Otherwise, for anything that adds/
changes a route, a gate, or modal wiring, smoke it before the PR.
