# ComfyUI math & strings — Primitives and Sliders

Constant, slider, seed and range nodes. Entry point: [`../SKILL.md`](../SKILL.md).

| Source | What it gives |
|---|---|
| `PrimitiveInt`, `PrimitiveFloat`, `PrimitiveBoolean`, `PrimitiveString`, `PrimitiveStringMultiline` (core) | One constant each |
| `CustomCombo` (core) | A dropdown with your own choices; outputs the STRING and its index |
| `ResolutionSelector` (core) | Width and height from an aspect ratio, megapixels and a multiple |
| `INTConstant`, `FloatConstant`, `StringConstant`, `StringConstantMultiline`, `BOOLConstant` (kjnodes) | The same as the core primitives |
| `Primitive integer [Crystools]` and its `float`, `string`, `string multiline`, `boolean` variants | The same again |
| `mxSlider`, `mxSlider2D` (mxtoolkit) | A draggable slider for one value, or a 2D pad for two |
| `easy rangeInt`, `easy rangeFloat` | A list of INTs or FLOATs |

## Seeds

Use the core `SeedNode` ("Seed") when several samplers share a seed. Its
"control after generate" setting offers fixed, increment, decrement and
randomize, like the seed widget on `KSampler`. The control runs in the browser:
a prompt sent to the API keeps the seed that it contains.

`Seed Everywhere` (cg-use-everywhere) is deprecated. Wire `SeedNode` into
`Anything Everywhere` instead.

## `easy rangeInt`

- `range_mode` = `step`: counts from `start` by `step`. `end_mode` decides
  whether `stop` itself is included.
- `range_mode` = `num_steps`: spreads `num_steps` values between `start` and
  `stop` and **rounds each to an INT**, so the spacing can be uneven.
