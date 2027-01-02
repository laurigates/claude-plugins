---
created: 2026-06-04
modified: 2027-01-02
reviewed: 2027-01-02
name: comfyui-node-scaffold
description: >-
  Local files only: a new ComfyUI node pack tree (TypeScript + bun build,
  CI, release-please, vitest+pytest) on @laurigates/comfy-modal-kit; no GitHub
  repo. Use when generating a new pack's files.
allowed-tools: Bash(cargo-generate generate *), Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/verify-pack.py *), Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/check-fleet-drift.py *), Bash(git init -b main), Bash(git add *), Bash(uv sync *), Bash(bun install), Bash(pre-commit install), Bash(just check *), Bash(just assets *), Bash(bun run build *), Bash(bun run test *), Bash(npm view *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-template-smoke.sh *), Read, Write, Edit, Grep, Glob, TodoWrite
---

# comfyui-node-scaffold

Bootstrap a new ComfyUI custom-node pack that matches the established
mobile-first **TypeScript + bun build** architecture of `comfyui-gallery-loader`,
`comfyui-sampler-info`, and `comfyui-touch-numeric`, leaving only the actual
node logic to implement.

Supporting material is split across `references/` by the path that needs it;
see [REFERENCE.md](REFERENCE.md) for the index.

## When to Use This Skill

| Use this skill when... | Use the alternative when... |
|---|---|
| Starting a new ComfyUI usability pack repo — TS toolchain and CI, Comfy Registry publish, and the widget-intercept/gesture skeleton before writing pack logic | You want the full pipeline (repo created + seeded + gitops-adopted) → `comfy-node` |
| Spinning up a `project:comfyui-nodes` backlog idea (touch-numeric, prompt-editor, model-gallery…) | Adding a node to an *existing* pack — this creates a **new** repo |

## The architecture it scaffolds

**TypeScript source in `src/` (entry `src/index.ts`), built to `web/dist/` via
`bun build`** — typed authoring against `@comfyorg/comfyui-frontend-types`,
browser-ESM output, the `/scripts/app.js` runtime import left unbundled. This
supersedes the old vanilla-JS (`web/js/*.js` + copied modal primitives)
template. The generated pack starts with an ADR (`docs/blueprint/adrs/0001-…`)
recording the decision, mirroring sampler-info's ADR-0010.

- **Type gate**: `bun run typecheck` → `tsc --noEmit` (never emits).
- **Emit**: `bun build ./src/index.ts --target browser --format esm --outdir
  web/dist --external '/scripts/*'`. If the pack ships a static data corpus,
  append `&& cp -R web/data web/dist/data`.
- **Serve**: `__init__.py` sets `WEB_DIRECTORY = "./web/dist"`; ComfyUI serves
  that tree at `/extensions/<name>/`.
- **Distribute**: `web/dist/` is committed (tracked) so git clone/update
  carries the served bundle; `[tool.comfy] includes = ["web/dist"]` also
  force-ships it to the registry, and `publish.yml` runs `bun run build` first.
- **The `/scripts/app.js` type shim**: a `paths` mapping in `tsconfig.json`
  points the rooted import at `src/comfyui-shims.d.ts` (TypeScript will not
  match an ambient `declare module` against a `/…` specifier). The emitted
  import string stays `/scripts/app.js` and `--external '/scripts/*'` keeps it
  unbundled.

## The vein

A frontend extension that intercepts `widget.onPointerDown` (modern Vue
frontend, `comfyui-frontend-package >= 1.40`) and opens a touch-friendly HTML
modal in place of a clunky native LiteGraph control. Widgets are matched **by
name** (generic across node packs); the enhancement is **additive** (graceful
fallback, never breaks serialized workflows); the modal is **touch-first** (16px
inputs, big tap targets, momentum scroll). The modal primitives come from
`@laurigates/comfy-modal-kit` (`openModalShell` / `fuzzyRank` /
`highlightMatches`) — **imported, not copied** — and `bun build` inlines them.

**Name-matching needs a gate when the modal's content is external.** The emitted
`TARGET_WIDGETS` set matches on name alone, which is correct for a modal that
renders the widget's *own* `options.values`. If your pack instead fills the modal
from a `folder_paths` listing, an endpoint, or a corpus, a node that hardcodes a
combo under the same name (RIFE VFI's `ckpt_name`) has its only valid choices
replaced with values it rejects — see `comfyui-node-authoring` § "A widget name
is not proof of its option source" for the overlap gate.

## Four variants

| Variant | Use when | Shape | Modal kit |
|---------|----------|-------|-----------|
| `frontend` (default) | No Python needed — pure widget UX (seed/numeric keypad, prompt editor, tooltips, enum recipes). | Empty `NODE_CLASS_MAPPINGS`; widget-intercept modal in `src/index.ts`. Like sampler-info / touch-numeric. | **imports** the kit |
| `backend` | Needs to read disk / serve thumbnails / add a node (model thumbnails, file listings). | Adds `<module>.py` (node + aiohttp endpoints, ComfyUI-bundled libs only) + a `tests/conftest.py` that stubs aiohttp/server so pytest is green. Like gallery-loader. | **imports** the kit |
| `gesture` | The UX is a **canvas interaction**, not a widget — drag/long-press on nodes or groups (resize, move, region-box). Must be recognizable on the **first** `pointerdown` — see the contract in variants.md. | Empty `NODE_CLASS_MAPPINGS`; a canvas pointer layer in `src/index.ts` with exported pure geometry helpers. Like touch-resize's corner grab-handles. | **no kit** |
| `shim` | The pack's whole job is **injecting scoped CSS / registering commands** to paper over upstream frontend bugs — no modal, no widget hook. | Empty `NODE_CLASS_MAPPINGS`; a `SHIMS` registry in `src/index.ts` with `applyCssShim`/`removeCssShim`, one managed `<style>` per shim driven by a boolean setting, + a jsdom lifecycle smoke test. Like comfyui-touch-shim. | **no kit** |

**Decision rule:** `frontend`/`backend` **with** `widgets` for a per-widget
modal; `frontend`/`backend` **without** `widgets` for a standalone modal opened
from the shared **Touch Tools** hub (the family's one action-bar button — a
scaffolded pack contributes a chooser row, never a button of its own); `gesture`
when the interaction is on the
canvas/node frame itself (no widget to hook); `shim` when the pack only injects
scoped CSS / registers commands to paper over an upstream frontend bug (no modal,
no widget). Add `backend` only when the feature
genuinely needs the server to read files or serve data. A non-bundled Python
dependency is never allowed — if you reach for one, it belongs in a separate
companion pack.

For what `widgets` changes about the emitted modal, and what the `gesture`
and `shim` skeletons contain, see
[references/variants.md](references/variants.md).

## How to run

The pack is generated from a [cargo-generate](https://cargo-generate.github.io/cargo-generate/)
template, [`templates/comfyui-node-pack/`](../../templates/README.md). It needs
`cargo-generate`, a Homebrew formula and a crate. When it is missing, ask the
user to install it.

Run it from the directory that holds the user's packs, or add
`--destination <parent-dir>`, so the new repo lands beside them. Take `<owner>`
(the registry publisher, also the GitHub account) and `<author>` from context: a
sibling pack's `pyproject.toml`, the git remote, or `gh api user`. They end up in
`pyproject.toml`, the repository URLs and `LICENSE`, and have no default.

Frontend-only pack:

```sh
cargo-generate generate --path ${CLAUDE_SKILL_DIR}/../../templates/comfyui-node-pack --name comfyui-touch-numeric --vcs none --silent --define "display_name=Touch Numeric" --define "description=Touch-friendly keypad + slider modal for seed and INT/FLOAT widgets." --define variant=frontend --define "widgets=seed,noise_seed,cfg,steps,denoise" --define "publisher=<owner>" --define "author_name=<author>"
```

The `backend`, standalone-modal, `gesture` and `shim` recipes, every value and
the banner-tagline rule are in [references/invocation.md](references/invocation.md).

What to know when it fails or surprises:

- **Keep `--silent`.** Without it every missing value is prompted for, and with
  no terminal that fails with `not a terminal`. With it, a missing required value
  is an error that names the value.
- **A value may not contain a double quote, a backslash, a backtick, `${` or a
  newline.** An apostrophe or `&` is fine. The run is refused.
- **A refused run leaves an empty directory**, and the next run then stops with
  `Target directory ... already exists`. Remove the empty directory first. An
  existing pack is never overwritten.
- **A misspelled `--define` name is ignored without a message**, so an optional
  value silently keeps its default.
- **The name is the repo and the served URL segment**, `comfyui-<kebab>`. An
  upper-case letter is lowercased; an underscore is refused.

## After scaffolding

In order:

```sh
cd comfyui-<name>
git init -b main
uv sync --group dev
bun install
pre-commit install
git add -A
just check
python3 ${CLAUDE_SKILL_DIR}/scripts/verify-pack.py .
```

The last command is the finishing-pass audit: it prints what the pack still
needs before it can be published, and exits 1 on an ERROR. On a fresh pack the
ERRORs are the missing artwork.

`just check` runs typecheck, build, lint and pytest, then vitest. On a fresh pack
exactly one test fails, `test_registry_display_assets_present`, because the
artwork is still a placeholder, and vitest is not reached. Check the rest with
`bun run test`. The full gate goes green after the glyph is drawn, `just assets`
has run and the PNGs are staged ([references/registry-readiness.md](references/registry-readiness.md)).

Seed `main` directly (the repo is unprotected until gitops adopts it) — pushing
a feature branch first would leave `main` missing on origin and force a rename
+ default-branch fixup later.

Then implement, and wire up infra:

1. **Implement the modal** in `src/index.ts` — tune `TARGET_WIDGETS` and replace
   the `openPicker` stub with the real modal body (`import { fuzzyRank } from
   "@laurigates/comfy-modal-kit"` for search, `openModalShell` for the dialog).
   For the standalone-modal shape, keep the Touch Tools hub wiring intact and
   swap the placeholder `pi pi-th-large` icon for a fitting PrimeIcon — see
   [references/variants.md](references/variants.md) § "The Touch Tools hub
   contract".
   For the `backend` variant, fill in `<module>.py`'s node + endpoints; widen
   `ALLOWED_EXTENSIONS` explicitly for any new file type read off disk. For the
   `gesture` variant, tune the pointer layer
   (`selectedNodes`/`nodeScreenRect`/`hitHandle`/`resizedGeometry`) and
   re-measure `CONFIG.handleHitRadius` against this pack's handle placement,
   keeping the gesture recognizable on the first `pointerdown` per the contract
   in [references/variants.md](references/variants.md). For the
   `shim` variant,
   replace the placeholder `SHIMS` entry — link the upstream issue, point the
   selector at a stable `data-testid`, keep each shim fail-soft.
2. **Add the repo to `gitops/repositories.tf`** with `comfy_registry = true`
   (and `release_please = true`). On apply, gitops pushes both the release-please
   App credentials **and** the `REGISTRY_ACCESS_TOKEN` secret. No per-repo secret
   creation is needed.

**Or skip steps 1–2 entirely:** run the **`/comfy-node`** orchestrator, which
chains scaffold → `gh repo create` → seed `main` → the gitops PR.

Before opening the registry PR, grade the pack's finishing pass — the artwork
gate, the `verify-pack.py` audit, and the registry-publishing facts are in
[references/registry-readiness.md](references/registry-readiness.md). What the
template produces, the invariants the emitted code assumes, and what it
deliberately does not generate are in
[references/implementing-the-pack.md](references/implementing-the-pack.md).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Scaffold a pack | The command in [How to run](#how-to-run); other variants in [references/invocation.md](references/invocation.md) |
| Verify a generated pack | `cd comfyui-X && bun install && just check` (one expected failure until the artwork is drawn) |
| Grade one pack's finishing pass | `python3 ${CLAUDE_SKILL_DIR}/scripts/verify-pack.py path/to/comfyui-X` |
| Sweep the whole fleet for drift | `python3 ${CLAUDE_SKILL_DIR}/scripts/check-fleet-drift.py` |
| Sweep one pack only | `python3 ${CLAUDE_SKILL_DIR}/scripts/check-fleet-drift.py --pack comfyui-X` |
| Test the template and the printed commands | `bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-template-smoke.sh` |
