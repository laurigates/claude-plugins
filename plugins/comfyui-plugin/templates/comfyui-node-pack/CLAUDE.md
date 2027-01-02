# CLAUDE.md

{% if variant == "backend" -%}
ComfyUI custom-node pack with a thin Python backend (a node + HTTP endpoints in `{{ py_module }}.py`) and a TypeScript frontend extension built to `web/dist/` via bun. See ADR-0001.
{%- elsif modal == "yes" -%}
Frontend-only ComfyUI custom-node pack. `__init__.py` is a loader stub; the whole extension is TypeScript in `src/`, built to `web/dist/` via bun. See ADR-0001.
{%- elsif shape == "gesture" -%}
Frontend-only ComfyUI custom-node pack in the canvas-gesture vein. `__init__.py` is a loader stub; the whole extension is TypeScript in `src/`, built to `web/dist/` via bun. See ADR-0001.
{%- else -%}
Frontend-only ComfyUI custom-node pack in the CSS/shim vein — scoped `<style>` injection + commands, no modal. `__init__.py` is a loader stub; the whole extension is TypeScript in `src/`, built to `web/dist/` via bun. See ADR-0001.
{%- endif %}

## The pattern ("the vein")

{% if shape == "gesture" -%}
A mobile-first ComfyUI usability pack in the *gesture* vein: instead of intercepting a single widget, a frontend extension adds a CANVAS-LEVEL pointer layer. A **selected** node (single tap selects it) grows corner grab-handles; a drag starting on one resizes the node. The gesture is recognized on the **first** `pointerdown` and suppressed there, so LiteGraph never opens a competing node-drag or canvas-pan transaction. The enhancement is **additive** (no-op fallback if `app.canvas` or the pointer model is absent — native corner-handle resize still works), **touch-first**, and never breaks serialized workflows (it only writes `node.pos` / `node.size`, both already serialized). Pure geometry helpers are exported from `src/index.ts` and unit-tested; DOM/canvas wiring stays below them.
{%- elsif shape == "shim" -%}
A home for SMALL, individually-toggleable stopgap fixes in the *CSS/shim* vein: a frontend extension that papers over upstream ComfyUI-frontend bugs by injecting scoped, managed `<style>` tags — one per shim, driven by a boolean setting — and registers commands. There are **no target widgets to hook** and **no modal**, so there is no `TARGET_WIDGETS` / `onPointerDown` wrapping and **no `@laurigates/comfy-modal-kit` dependency**. Every shim links the upstream issue it papers over (in `upstream` + the settings tooltip) and is deleted the release the upstream fix ships. Selectors target stable `data-testid` hooks where the frontend provides them; anything keyed on compiled Tailwind class chains is brittle and expected to rot, so each shim **fails soft** (a dead selector styles nothing, never throws). The CSS-shim lifecycle helpers are exported so the jsdom smoke test can prove inject / idempotent / remove.
{%- elsif shape == "standalone" -%}
A mobile-first ComfyUI usability pack in the *standalone-modal* vein: instead of intercepting a per-node widget, a frontend extension opens a STANDALONE modal from the app chrome — a command (palette/hotkey-bindable), a menu entry under Extensions > Touch Tools, and a row in the shared Touch Tools chooser. There are **no target widgets to hook** (a manager, dashboard, or gallery-actions panel), so there is no `TARGET_WIDGETS` / `onPointerDown` wrapping. The modal is **touch-first** (16px inputs to avoid iOS zoom, big tap targets, momentum scroll); its primitives come from `@laurigates/comfy-modal-kit` (`openModalShell` / `fuzzyRank` / `highlightMatches`), imported and inlined by `bun build` — not copied into the pack. `openShell()` is exported so the jsdom mount test can prove the modal body renders.
{%- else -%}
A mobile-first ComfyUI usability pack: a frontend extension that intercepts a widget interaction (`widget.onPointerDown`, modern Vue frontend) and opens a touch-friendly HTML modal in place of a clunky native LiteGraph control. Widgets are matched **by name** (generic across node packs), the enhancement is **additive** (graceful fallback to the native control, never breaks serialized workflows), and the modal is **touch-first** (16px inputs to avoid iOS zoom, big tap targets, momentum scroll). The modal primitives come from `@laurigates/comfy-modal-kit` (`openModalShell` / `fuzzyRank` / `highlightMatches`), imported and inlined by `bun build` — not copied into the pack.
{%- endif %}

## File layout

| Path | Purpose |
|------|---------|
| `src/index.ts` | {% if shape == "gesture" %}The extension: canvas pointer layer + exported pure geometry helpers.{% elsif shape == "shim" %}The extension: CSS-shim registry + boolean-setting lifecycle (no kit).{% elsif shape == "standalone" %}The extension: Touch Tools hub entry + modal (consumes the kit).{% else %}The extension: widget interception + modal (consumes the modal kit).{% endif %} |
| `src/comfyui-shims.d.ts` | Types the `/scripts/app.js` runtime import (via the `paths` mapping in `tsconfig.json`). |
| `__init__.py` | Loader stub. {% if variant == "backend" -%}
Imports node mappings from the backend module; exports `WEB_DIRECTORY = "./web/dist"`.
{%- else -%}
Empty `NODE_CLASS_MAPPINGS`; exports `WEB_DIRECTORY = "./web/dist"`.
{%- endif %} |
{% if variant == "backend" %}| `{{ py_module }}.py` | Node + HTTP endpoints. Bundled libs only; arbitrary-path endpoints gate on an extension whitelist. |
{% endif %}| `web/dist/` | **Generated** by `bun run build`, committed (tracked) so git clone/update carries it. ComfyUI serves it at `/extensions/{{ project-name }}/`. |
| `pyproject.toml` | Comfy Registry metadata. `PublisherId` + `version` are the fields you touch; `[tool.comfy] includes = ["web/dist"]` force-ships the built output. |
| `tsconfig.json` / `biome.json` / `knip.json` | Strict TS config, Biome lint/format, knip dead-code. |
| `.github/workflows/` | `ci.yml` (tsc+build/biome/vitest/ruff/pytest/gitleaks), `publish.yml` (builds then publishes when a GitHub release is published), `release-please.yml`. |
| `tests/js/` | Vitest suite importing the `.ts` source directly.{% if variant == "backend" %} `tests/test_init.py` is the pytest backend suite.{% else %} `tests/test_init.py` is a pytest loader-stub smoke test.{% endif %} |
| `justfile` | `build`, `lint`, `format`, `test`, `check` recipes — the local CI gate. |

## Hard rules

- **Pack directory name is part of the URL.** `web/dist/index.js` is served at
  `/extensions/{{ project-name }}/index.js`. Renaming the pack dir breaks every fetch. If
  unavoidable, sync `EXT_NAME` in the source.
- **TypeScript source, bun build.** Author in `src/` (entry `src/index.ts`),
  build to `web/dist/` via `bun build ./src/index.ts --target browser --format
  esm --outdir web/dist --external '/scripts/*'`. `tsc --noEmit` is the type
  gate; `bun build` is the emit — they are decoupled. The `/scripts/app.js`
  import is left **unbundled** (resolved at runtime against ComfyUI's served
  module). See ADR-0001.
- **{% if variant == "backend" -%}
No new Python dependencies. Backend uses ComfyUI-bundled libs only (aiohttp, folder_paths, server). A feature needing another lib → a separate companion pack.
{%- else -%}
No Python dependencies. The pack is frontend-only; a feature genuinely needing Python belongs in a separate companion pack.
{%- endif %}**
- **{% if modal == "yes" -%}
**Modal primitives come from `@laurigates/comfy-modal-kit`** — import them, do NOT copy `modal-shell.js`/`modal-fuzzy.js` into the pack. `bun build` inlines the imported code into `web/dist`.
{%- elsif shape == "gesture" -%}
**No modal kit.** This gesture pack has no widget to hook and no modal; it adds a canvas pointer layer with self-contained pure helpers.
{%- else -%}
**No modal kit.** This shim pack has no widget to hook and no modal; it injects scoped, managed `<style>` tags (one per shim, driven by a boolean setting) and registers commands.
{%- endif %}**
- **Additive only.** Never clobber an existing tooltip/control; fall back to
  the native widget when there's no match. Never fabricate data.
- {% if shape == "gesture" -%}
**A gesture must be recognizable on the first `pointerdown`.** The layer reads `app.canvas` / `ds.scale` / `ds.offset`, hit-tests that first event, and suppresses it at window capture — no move-stream classification, and never a `touch-action` override (that unbalances `Comfy.SimpleTouchSupport`'s `touchCount`). Write geometry by assignment (`node.size = [w, h]`), never in place. Keep the no-op fallback so native corner-handle resize always works.
{%- elsif shape == "shim" -%}
**Selectors are version-sensitive.** Each shim injects CSS keyed on frontend DOM. Prefer stable `data-testid` hooks; keep every shim FAIL-SOFT (a dead selector styles nothing) so a frontend change never breaks the pack.
{%- elsif shape == "standalone" -%}
**Launcher fields come from the kit, not by hand.** `makeHubEntry` builds `commands` / `menuCommands`; `installHubButton` builds the family's single `actionBarButtons` entry. The two results are KEY-DISJOINT and must be spread as siblings, never hand-merged — a second spread carrying `commands` would orphan this pack's command (the menu row vanishes, and a user keybinding on the orphaned id is re-added at boot with no isRegistered gate, squatting its combo and throwing on press). Do not add a per-pack action-bar button: the family owns exactly one, the Touch Tools hub.
{%- else -%}
**Frontend hook is version-sensitive.** The modal opens via `widget.onPointerDown`. Keep an explicit button-widget fallback if you depend on the modal being reachable.
{%- endif %}
- **Never hand-edit `CHANGELOG.md` or the `version` field** — release-please
  owns them (conventional commits drive the bump).

## Dev workflow

```sh
uv sync --group dev          # ruff, pytest, pre-commit
bun install                  # TypeScript, Biome, Vitest, knip, {% if modal == "yes" %}@laurigates/comfy-modal-kit (inlined at build){% elsif shape == "gesture" %}(no modal kit — gesture pack){% else %}(no modal kit — CSS/shim pack){% endif %}
pre-commit install
just check                   # typecheck + build + lint + test — the local CI gate
```

Iterating on the frontend needs a **`bun run build`** (the served file is
`web/dist/index.js`, not the source) plus a browser hard-refresh — no ComfyUI
restart.{% if variant == "backend" %} Changes to `{{ py_module }}.py` (backend) DO require a ComfyUI restart.{% endif %}

### Endpoint reachability check

```sh
curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8188/extensions/{{ project-name }}/index.js
```

## Verify the frontend API against the sourcemap

The ComfyUI frontend (`comfyui-frontend-package`) ships **minified**, and
its API moves between releases, so reading the running app's objects by guessed
names (or trusting old tutorials) is unreliable. The TypeScript types
from `@comfyorg/comfyui-frontend-types` cover `ComfyApp` but **not** the internal
`LGraphNode` / `LGraphCanvas` / widget interfaces (un-exported). Model the small
surface you touch with local structural interfaces, and verify the real shape
against the bundled sourcemap before coding against a LiteGraph / canvas API.

LiteGraph's chunk (`litegraph-*.js.map` in 1.62.3, `api-*.js.map` before) is under
`.venv/lib/python*/site-packages/comfyui_frontend_package/static/assets/`. The
`.js.map` embeds the original TypeScript in `sourcesContent` — grep that, not the
minified `.js`:

```sh
cd .venv/lib/python*/site-packages/comfyui_frontend_package/static/assets
grep -l 'class LGraphGroup' *.js.map  # find the chunk
```

Facts worth confirming this way (recheck on a `comfyui-frontend-package` bump):
`LiteGraph.NODE_TITLE_HEIGHT` (30); `canvas.selectedItems` is a
`Set<Positionable>` holding nodes + groups + reroutes; `canvas.selected_nodes` is
a deprecated node-only dictionary; canvas zoom is **wheel-driven**
(`processMouseWheel`).

Two gotchas that follow: discriminate selected items by **shape, not
class name** (the class is renamed under minification); and to suppress native
zoom during a gesture, intercept `wheel` (capture, `passive:false`,
`preventDefault`), not just pointer events. Record what you confirm in a
"Verified frontend API" table above so the next change doesn't re-derive it.

## Releases

Merge the release-please PR → the published GitHub release triggers
`publish.yml`, which runs `bun run build`, publishes via
`Comfy-Org/publish-node-action`, attaching the release notes as the per-version registry changelog (the "Updates" section). Requires the
`REGISTRY_ACCESS_TOKEN` repo secret. Use conventional commits; release-please
maintains `CHANGELOG.md` and the version bump PR.
