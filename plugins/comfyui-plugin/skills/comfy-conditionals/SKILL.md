---
created: 2026-07-07
modified: 2026-12-23
reviewed: 2026-12-23
name: comfy-conditionals
description: >-
  ComfyUI predicate/boolean nodes: compare, AND/OR/XOR/NOT, ternary, null/empty/type probes, ExecutionBlocker. Use when forming the boolean that drives a workflow switch or blocker.
allowed-tools: Read, Grep, Glob
---

# ComfyUI conditionals

Predicate → BOOLEAN → branch. This skill covers how the decision is formed;
where the signal goes afterwards is `comfy-flow-control`.

ComfyUI core covers most of this now. Reach for a custom pack only for what
core lacks: null and empty probes, an `ExecutionBlocker` gate, and XOR.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Forming the boolean/predicate that drives a switch or blocker in a workflow | Routing the signal after the decision is made -> `comfy-flow-control` |
| Comparing values, combining booleans, detecting null/empty | Computing a numeric (non-boolean) value -> `comfy-math-strings` |

## Node names

The tables give the **registered type** (`class_type` in API JSON, `type` in
workflow JSON), not the title shown in the editor. Essentials types end in `+`
(`SimpleComparison+`) and easy-use types start with `easy `. Before writing a
node into a workflow, confirm that the instance has it and read its inputs:

```bash
curl -s http://127.0.0.1:8188/api/object_info/ComfyMathExpression | jq '.[].input'
```

An empty object (`{}`) means that the node is not installed.

## Which compare node?

| Need | Core node | Pack alternative |
|---|---|---|
| Compare numbers, with or without arithmetic (`a + b > c`, `a > 3 and b < 2`) | `ComfyMathExpression`, third output (`BOOL`) | `easy compare`, `ImpactCompare`, `SimpleComparison+` |
| Compare two values of any type | none | `easy compare` (`==`, `!=`, `<`, `>`, `<=`, `>=`, and `a > 0` style presets), `ImpactCompare` (`a = b`, `a <> b`, `a > b`, …, `tt`, `ff`) |
| Compare strings (equal, starts with, ends with) | `StringCompare` | `easy mathString` |
| Substring in a string | `StringContains` | |
| Regex match on a string | `RegexMatch` | `LogicGateCompareString` (logicutils) |
| Null, empty-mask, SDXL and file-exists probes | none | See [references/probes-and-logicutils.md](references/probes-and-logicutils.md) |

`ComfyMathExpression` accepts INT, FLOAT and BOOLEAN inputs named `a` to `z`;
in API JSON they are `values.a`, `values.b`, and so on. Its `BOOL` output is
the truth value of the result, so `a - b` is True whenever the two differ.

### What fits a BOOLEAN input

ComfyUI rejects the prompt when a FLOAT or INT output is linked to a BOOLEAN
input (`return_type_mismatch`). Outputs that are already BOOLEAN: the third
output of `ComfyMathExpression`, `easy compare`, `ImpactCompare`,
`SimpleComparison+`, `LogicGateCompare`.

`SimpleMathCondition+` (essentials) is **not** a predicate node despite its
name. It takes the condition as its `evaluate` input, evaluates one of two
expressions, and returns INT and FLOAT.

## Boolean algebra

| Operator | Core | Pack alternative |
|---|---|---|
| AND / OR of any number of inputs | `ComfyAndNode`, `ComfyOrNode` | `ImpactLogicalOperators` (exactly two inputs) |
| XOR | `ComfyMathExpression` with `a != b` on two booleans | `ImpactLogicalOperators`, operator `xor` |
| NOT | `ComfyNotNode` | `ImpactNeg`, `LogicGateInvertBasic` |
| Bitwise on INT | none | `LogicGateBitwiseAnd` / `Or` / `Xor` / `Not` / `Shift` (logicutils) |

`ComfyNotNode`, `ComfyAndNode` and `ComfyOrNode` accept any type and use
Python truthiness, so an empty string or `0` counts as False. An image tensor
does not have a single truth value and raises.

## Branching

### Lazy if-then-else (skips the discarded branch)

| Node | Inputs |
|---|---|
| `ComfySwitchNode` (core, "If/Else Switch") | `switch`, `on_true`, `on_false` |
| `easy ifElse` | `boolean`, `on_true`, `on_false` |
| `ImpactConditionalBranch` | `cond`, `tt_value`, `ff_value` |
| `LazySwitchKJ` (kjnodes) | `switch`, `on_true`, `on_false` |

An unconnected side of `ComfySwitchNode` yields None without an error, so check
that both sides are wired when either can be selected.

`ImpactConditionalBranchSelMode` is **eager** on current ComfyUI: its inputs are
not lazy, so both branches run. It was a workaround for old versions; use
`ImpactConditionalBranch`.

### Eager pick

`SimpleCondition+` (essentials) computes both `on_true` and `on_false` before it
picks. Use it for constants, not for sampler chains. With `on_false`
unconnected it returns an `ExecutionBlocker` when the condition is false, so it
also works as a gate.

## ExecutionBlocker: skipping a path

`easy blocker` takes `in` and a BOOLEAN `continue` (default False). It passes
the value through on True and returns an `ExecutionBlocker` on False.

The ComfyUI executor handles the blocker, not the receiving nodes: a node with
a blocker on any executed input is never called, and all its outputs become
blockers. The skip therefore reaches everything downstream, including output
nodes such as `SaveImage`, preview nodes and pass-through bridges. The run
still ends with status `success`.

```
LoadImage ─┬─► GetImageSize ─ width ─► ComfyMathExpression "a > 1024" ─ BOOL ─┐
           │                                                                  ▼ continue
           └────────────────────────────────────────────► easy blocker (in) ──► KSampler chain ─► SaveImage
```

Consequences:

- **A merge point is blocked too.** A node that joins a blocked path with a live
  one is skipped. Join them with a lazy switch that does not select the blocked
  side.
- **Upstream still runs.** A blocker only stops what follows it. To avoid
  computing the value, use a lazy switch.
- **There is no message.** A blocked output node just has no output. Put a
  `PreviewAny` on the BOOLEAN to see which way the gate went.

## Recipes

[references/recipes.md](references/recipes.md): skip a detailer when no face is
found, and a gate on several criteria.

## Gotchas

[references/gotchas.md](references/gotchas.md): float equality, what
`easy isNone` counts as none, stale file probes, and probes that cannot see
unwired inputs.

## Cross-refs

- `comfy-flow-control`: the switches, demuxes and loops that consume the boolean.
- `comfy-math-strings`: values that feed a comparison.
- `comfy-debug-preview`: showing the BOOLEAN after a run.
