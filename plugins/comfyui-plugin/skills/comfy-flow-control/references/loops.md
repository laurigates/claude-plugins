# ComfyUI flow control — Loops

Core `StartLoop` / `EndLoop` and easy-use `forLoop` / `whileLoop`. Entry point: [`../SKILL.md`](../SKILL.md).

For a batch of independent images, a loop is rarely needed: samplers take a
batch, and a node that receives a **list** already runs once per item. Use a
loop when an iteration needs the previous one's result, or when a batch does
not fit in memory.

## Core: `StartLoop` and `EndLoop`

| `StartLoop.mode` | Settings | Iterates over |
|---|---|---|
| `simple` | `num_iterations` | 0 to n-1 |
| `For` | `start_iteration_index`, `max_iteration` (exclusive), `step` (at least 1) | the range |
| `List` | `list` | the items, on the `list_item` output |

- `StartLoop` outputs: `iteration_index`, `is_first`, `is_last`, `list_item`,
  `current_iteration_value`.
- Carry a value: set `initial_iteration_value`, read `current_iteration_value`
  in the body, and wire the new value to `EndLoop.next_iteration_value`.
- `EndLoop.output_value` with `accumulate` on returns one value per iteration as
  a list; off, only the last.
- Every path out of the body has to end at `EndLoop`. A dangling preview or save
  rejects the prompt ("Loop body is not closed"); wire its output to
  `EndLoop.terminations`, and it runs on every iteration.
- Nest a loop by wiring the outer `iteration_index` to the inner
  `parent_iteration`.
- `cache_iterations` is off by default, so every iteration runs again on each
  queue.

There is no condition input. To stop early, use the while loop in easy-use.

In API JSON the mode settings are prefixed, and `cache_iterations` and
`accumulate` are required. This sums 0+1+2 and returns `0, 1, 3`:

```json
{
  "1": {"class_type": "StartLoop", "inputs": {"mode": "simple", "mode.num_iterations": 3, "cache_iterations": false, "initial_iteration_value": 0}},
  "2": {"class_type": "ComfyMathExpression", "inputs": {"expression": "a + b", "values.a": ["1", 0], "values.b": ["1", 4]}},
  "3": {"class_type": "EndLoop", "inputs": {"accumulate": true, "output_value": ["2", 1], "next_iteration_value": ["2", 1]}},
  "4": {"class_type": "PreviewAny", "inputs": {"source": ["3", 0]}}
}
```

## easy-use

| Loop | Setup |
|---|---|
| `easy forLoopStart` → body → `easy forLoopEnd` | `total` iterations; `index` output; carried slots `initial_value1` to `19` in, `value1` to `19` out |
| `easy whileLoopStart` → body → `easy whileLoopEnd` | `condition` on the end node is checked after each iteration; carried slots `initial_value0` to `19` |
| `easy loadImagesForLoop` → body → `easy forLoopEnd` | One image of `directory` per iteration, with its `name` |

- Wire `flow` from the start node to the end node.
- Write the new value of a carried slot to the same-numbered input on the end
  node.
- A while loop whose `condition` never turns False runs until it is
  interrupted. Carry a counter and AND a maximum into the condition.
- `total` of 0 skips the body and returns the initial values.

## How loops run

Loops expand on the server while the prompt runs. Core expands all iterations
when `StartLoop` executes. easy-use adds the next copy of the body each time
`easy whileLoopEnd` finds its condition True. The browser only sends the small
original graph, so a high count costs server memory and time, not browser
memory.
