---
created: 2026-07-07
modified: 2026-12-23
reviewed: 2026-12-23
name: comfy-flow-control
description: >-
  ComfyUI routing nodes: typed switches, index switches, broadcast (Anything Everywhere), pipe/context bundles, for/while loops, ExecutionBlocker gates. Use when wiring where a signal routes in a workflow.
allowed-tools: Read, Grep, Glob
---

# ComfyUI flow control

Routing, switching, broadcast, bundling, looping, gating: where the signal goes
once the decision is made.

ComfyUI core has a lazy if/else switch, a named N-way branch and loops. Use a
custom pack for index switches, demuxes, broadcast wires and bundles.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Wiring how a signal routes, switches, broadcasts, loops, or is gated | Forming the predicate that drives the route -> `comfy-conditionals` |
| Picking a switch / index-switch / broadcast node | Debugging or inspecting a routed value -> `comfy-debug-preview` |

## Node names

The tables give the **registered type**. Crystools and rgthree register under names
with the pack in brackets: `Switch any [Crystools]`, `Any Switch (rgthree)`.
Check that an instance has a node, and its inputs, with
`curl -s http://127.0.0.1:8188/api/object_info` piped through `jq`.

## Pick a switch

| You have… | Node | Lazy? |
|---|---|---|
| 2 inputs of any type, BOOLEAN selector | `ComfySwitchNode` (core) | yes |
| Same, in a graph already built on a pack | `easy ifElse`, `Switch any [Crystools]`, `ImpactConditionalBranch`, `LazySwitchKJ` | yes |
| Same, with sockets typed to one type | `Switch image [Crystools]`, also `string`, `conditioning`, `latent`, `mask` | yes |
| N inputs picked by name | `BranchNode` (core, experimental) | yes |
| N inputs, INT selector from 0 | `easy anythingIndexSwitch`, `easy imageIndexSwitch`, `easy textIndexSwitch`, `easy conditioningIndexSwitch` | yes |
| N inputs, INT selector from 1 | `ImpactSwitch` | yes |
| First input that is not None | `Any Switch (rgthree)` | no |
| 1 input to one of several outputs (demux) | `easy ab`, `easy anythingInversedSwitch`, `ImpactInversedSwitch` | n/a |
| Toggle LoRAs in a stack | `Power Lora Loader (rgthree)` | n/a |
| Mute or bypass whole groups by hand | `Fast Groups Muter (rgthree)`, `Fast Groups Bypasser (rgthree)` | n/a |

- `easy imageSwitch` and `easy textSwitch` are **eager**: both inputs are
  computed. `easy textSwitch` also takes an INT (1 or 2), not a BOOLEAN. Use
  `ComfySwitchNode` for both.
- The `easy *IndexSwitch` nodes have 20 inputs, but the `index` widget stops at
  9. Higher indexes need a linked INT.
- The easy, Impact and core demuxes put an `ExecutionBlocker` on the outputs
  that were not chosen, so those paths are skipped. `Switch from any [Crystools]`
  puts None there instead, and the next node usually fails on it.

### Lazy vs eager

A lazy switch asks only for the selected input, so nodes that feed only the
other input do not run. An eager one computes every connected input first.

`Any Switch (rgthree)` has to be eager, because it looks at the values. It is
meant for inputs that are muted: a muted upstream node gives None and the
switch falls through to the next input. It is not a way to save compute.

A lazy branch is still **validated** when the prompt is queued: a missing model
file or image on the unselected side rejects the whole prompt.

## Broadcast routing: `cg-use-everywhere`

`Anything Everywhere` has no outputs. A value wired into it is delivered to
every unconnected input of the same type. The browser turns this into ordinary
links when it queues, so the exported API JSON has real links, while the
workflow JSON does not.

- Limit where a broadcast goes with restrictions on the node (double-click it):
  regexes for receiver title, input name and group, plus group and colour rules.
- The former separate nodes `Anything Everywhere?` (Anything Somewhere),
  `Anything Everywhere3` (Triplet), `Prompts Everywhere` and `Seed Everywhere`
  are deprecated and are replaced with a restricted `Anything Everywhere` on load.
- **Conflicts**: when two broadcasters match one input, the higher priority
  wins. More restrictive nodes get a higher priority. On a **tie no connection
  is made**, and the input gets a red cross.

Broadcast suits values that are the same everywhere (model, VAE, seed). For
intermediate values an explicit wire is easier to follow.

## Context vs pipe bundles

rgthree `Context (rgthree)` and easy-use `PIPE_LINE` both carry several values
on one wire but are not interchangeable. Pick one per workflow. Comparison:
[references/context-vs-pipe-bundles.md](references/context-vs-pipe-bundles.md).

## Loops

Core `StartLoop` and `EndLoop` cover counted, range and list loops with a
carried value. easy-use adds a while loop. How each expands, and how to nest
and terminate them: [references/loops.md](references/loops.md).

## Execution gating

| Node | What it does |
|---|---|
| `easy blocker` | `continue=False` returns an `ExecutionBlocker`: everything downstream is skipped. Semantics in `comfy-conditionals`. |
| `ImpactExecutionOrderController` | Passes `signal` and `value` through. Whatever consumes its `value` output runs after the node that produced `signal`. |
| `ImpactConditionalStopIteration` | Stops the browser's automatic re-queueing. It does not stop a loop. |

## Recipes

[references/recipes.md](references/recipes.md): a toggleable LoRA stack, an
optional upscale pass, and turning broadcast wires into real links.

## Gotchas

[references/gotchas.md](references/gotchas.md): unwired switch sides, blocked
merges, Context precedence, loop size.

## Cross-refs

- `comfy-conditionals`: predicates, comparisons, null checks, blocker semantics.
- `comfy-debug-preview`: previews on a routed path.
- `comfy-math-strings`: the primitives that drive a selector.
- `comfy-subgraphs-app-mode`: packaging part of a graph for reuse.
- `comfy-workflow-layout`: reroutes and visual cleanup.
