---
created: 2026-07-07
modified: 2026-12-23
reviewed: 2026-12-23
name: comfy-cli
description: >-
  The `comfy` CLI for ComfyUI: install/update/bisect custom nodes, snapshot/restore state, publish to the registry, run workflows headlessly. Use when the user runs `comfy`, `comfy node`, or `comfy run`.
allowed-tools: Bash(comfy node *), Bash(comfy run *), Bash(comfy model *), Bash(comfy which *), Bash(comfy env *), Bash(comfy outdated *), Bash(comfy jobs watch *), Bash(pipx upgrade comfy-cli), Bash(journalctl *), Bash(diff *), Bash(mkdir *), Read, Grep, Glob
---

# comfy CLI on an existing ComfyUI install

`comfy` (comfy-cli) is the upstream Comfy Org Python CLI. This skill covers
using it beside a ComfyUI that something else already runs, such as a systemd
unit. Facts here were checked against comfy-cli 1.33.0 with ComfyUI-Manager 4.7
(ComfyUI 0.50.0); `comfy <command> --help` settles any difference.

Run `comfy env` first. It prints the workspace, the Python the CLI found, the
Manager state and whether a server answers. If the workspace is wrong, pin it
once with `comfy set-default <comfyui-root>`, or pass
`comfy --workspace <comfyui-root> …` per call.

The CLI's lifecycle commands assume *it* owns the server process. With a
service manager in charge, the useful surface is **custom-node management**,
**headless workflow execution** and **snapshots**.

`comfy node …` needs the Manager as a pip package in the ComfyUI venv:
`<venv>/bin/python -m pip install -r manager_requirements.txt`. A legacy git
clone in `custom_nodes/` gives "ComfyUI-Manager not found"; run
`comfy manager migrate-legacy`.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| The user asks to use the `comfy` CLI - install/update/bisect nodes, snapshot/restore, publish, run workflows headlessly | Managing custom nodes via the ComfyUI-Manager UI directly |
| Running a workflow via `comfy run --workflow ... --wait` | Smoke-testing a pack's routes and UI, or running without comfy-cli -> `comfyui-pack-live-smoke` |

## What to use

| Task | Command |
|---|---|
| List installed custom nodes | `comfy node simple-show installed` |
| See what is behind upstream (read-only) | `comfy outdated` |
| Install a custom node by registry id or git URL | `comfy node install <id-or-url> --exit-on-fail` |
| Install a version straight from the registry API (hidden command; use when the node is new and the Manager does not list it yet) | `comfy node registry-install <node-id>` |
| Install all custom nodes referenced by an imported workflow | `comfy node install-deps --workflow path/to/workflow.json` |
| Update one or more nodes | `comfy node update <name> [<name> ...]` |
| Update every custom node | `comfy node update all` |
| Reinstall a node's Python requirements (after a venv rebuild or import error) | `comfy node fix <name>` |
| Snapshot current node state to JSON | `comfy node save-snapshot --output snapshots/$(date -I).json` |
| Restore the nodes from a snapshot | `comfy node restore-snapshot snapshots/<file>.json` |
| Restore the pip packages too | the same, plus `--pip-non-url --pip-non-local-url --pip-local-url` |
| Bisect which custom node is breaking startup | `comfy node bisect start` then `good`/`bad` |
| Generate a dep manifest for a workflow you're sharing | `comfy node deps-in-workflow --workflow X.json --output X.deps.json` |
| Run a workflow against the running server and wait for it | `comfy run --workflow path.json --wait --timeout 600` |
| Show installed models in a table | `comfy model list` |
| Inspect workspace / running-server state | `comfy which`, `comfy env` |

## What NOT to use when a service manager runs ComfyUI

| Command | Why not |
|---|---|
| `comfy launch [--background]` | Starts a second ComfyUI that competes for the port and the GPU. Use the service manager. |
| `comfy stop --port <N>` | Stops **any** local ComfyUI listening on that port, including one the CLI did not start; a `Restart=always` unit then brings it back. `--dry-run` shows the target. |
| `comfy install` | Creates a new install. |
| `comfy update comfy` / `comfy update all` | Runs `git pull` and an unconstrained `pip install -r requirements.txt`; `all` also mass-updates every custom node. Prefer the recipe with a constraints file. |
| `comfy standalone` | Builds a portable Python interpreter. |

## Recipes

Before a multi-step task — importing a workflow with unknown nodes, a headless `comfy run`, a mass node update, bisecting a startup `IMPORT FAILED`, or `comfy node fix` after a venv rebuild — follow the matching recipe in [references/recipes.md](references/recipes.md).

## Pitfalls

Read [references/pitfalls.md](references/pitfalls.md) before running `comfy run`, `comfy node install/update/fix`, `comfy model download/remove`, or upgrading comfy-cli itself, and whenever a command fails or a node won't load. It covers `comfy run` returning before the workflow ends, `registry-install` for Pending versions, Pending vs Flagged status, which Python the Manager installs into, old diffusers/peft against transformers 5.x, tarball-snapshot packs, CamelCase dir names, and reading the right service boot in `journalctl`.

## References

- comfy-cli source: <https://github.com/Comfy-Org/comfy-cli>
- Command reference: <https://docs.comfy.org/comfy-cli/reference>
- ComfyUI's HTTP and websocket API: <https://docs.comfy.org/development/comfyui-server/comms_overview>
- ComfyUI-Manager (the `comfyui_manager` pip package): <https://github.com/Comfy-Org/ComfyUI-Manager>
