# comfyui-node-scaffold — Invocation Recipes and Values

Every invocation beyond the frontend-only example in
[`../SKILL.md`](../SKILL.md) § "How to run", the full list of values, and the
tagline rule that decides what the banner renders.

## Invocation recipes

Pack with a Python backend:

```sh
cargo-generate generate --path ${CLAUDE_SKILL_DIR}/../../templates/comfyui-node-pack --name comfyui-model-gallery --vcs none --silent --define "display_name=Model Gallery" --define "description=Touch-first card-grid picker for the folder-backed model combos." --define variant=backend --define "widgets=lora_name,ckpt_name,vae_name,control_net_name" --define "publisher=<owner>" --define "author_name=<author>"
```

Standalone-modal pack (manager or dashboard opened from the app chrome: a modal
variant with **no** `widgets`):

```sh
cargo-generate generate --path ${CLAUDE_SKILL_DIR}/../../templates/comfyui-node-pack --name comfyui-touch-manager --vcs none --silent --define "display_name=Touch Manager" --define "description=Touch-first node/extension manager modal opened from the toolbar." --define variant=backend --define "publisher=<owner>" --define "author_name=<author>"
```

Canvas-gesture pack (resize/move/region — no widget, no modal, no kit):

```sh
cargo-generate generate --path ${CLAUDE_SKILL_DIR}/../../templates/comfyui-node-pack --name comfyui-touch-resize --vcs none --silent --define "display_name=Touch Resize" --define "description=Selection-gated corner grab-handle resize for ComfyUI nodes and groups on touch." --define variant=gesture --define "publisher=<owner>" --define "author_name=<author>"
```

CSS/shim pack (scoped `<style>` injection + commands — no modal, no widget, no kit):

```sh
cargo-generate generate --path ${CLAUDE_SKILL_DIR}/../../templates/comfyui-node-pack --name comfyui-touch-shim --vcs none --silent --define "display_name=Touch Shim" --define "description=Stopgap mobile CSS shims for upstream ComfyUI frontend bugs." --define variant=shim --define "publisher=<owner>" --define "author_name=<author>"
```

## Values

`--name` and `--destination` are cargo-generate's own options. Everything else is
a `--define "<name>=<value>"`.

| Value | Meaning |
|-------|---------|
| `--name` | Repo name and served URL segment, `comfyui-<kebab>` |
| `--destination` | Parent directory; default is the current one |
| `display_name` | Comfy `DisplayName` |
| `description` | One line, registry-facing |
| `variant` | `frontend` (default), `backend`, `gesture` or `shim` |
| `widgets` | Comma-separated target widget names, written to `TARGET_WIDGETS`. **Left out** of a modal variant, the pack gets the standalone modal instead. Ignored by `gesture` and `shim` |
| `subfamily` | Accent palette: `touch` (default, orange) or `info` (blue) |
| `tagline` | Banner subtitle, at most 46 characters; see [The banner tagline](#the-banner-tagline-is-not-the-description) |
| `publisher` | Required: registry publisher, also the GitHub owner |
| `author_name` | Required: name in `pyproject.toml`, `LICENSE` and the ADR |
| `workflows_repo` | `owner/repo` whose published `reusable-clear-autorelease-labels.yml` the pack's `clear-autorelease-labels.yml` calls. The default is in the template's `cargo-generate.toml` |

## The banner tagline is not the description

`banner.svg` renders its subtitle at 44px starting at x=340 on a 1344px canvas,
so anything past **~46 characters runs off the edge** — invisible until someone
rasterizes the PNG and looks at it. Without a `tagline` one is taken from the
description (first clause, cut at a word boundary), with a warning when it had to
be cut. Set it for anything better than a machine truncation:

```sh
--define "description=Drag one output onto another to take over its downstream links — reroute a connection's source." --define "tagline=Move a connection's source in one drag"
```
