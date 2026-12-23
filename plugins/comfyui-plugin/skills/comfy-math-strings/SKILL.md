---
created: 2026-07-07
modified: 2026-12-23
reviewed: 2026-12-23
name: comfy-math-strings
description: >-
  ComfyUI compute/string nodes: constants, sliders, math expressions, string concat/split/replace/regex, type conversion, JSON/list utilities. Use when computing a value or assembling a string in a workflow.
allowed-tools: Read, Grep, Glob
---

# ComfyUI math & strings

Compute and assemble: numbers in, numbers out; strings in, strings out; plus
the nodes that hold a constant or expose a slider.

ComfyUI core covers expressions, regex, formatting, JSON fields and seeds.
Custom packs add sliders, ranges, widget reading and tag tidying.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Computing a value or assembling a string in a workflow | Forming a boolean from that computation -> `comfy-conditionals` |
| Converting between types (anything -> int/float/string) | Displaying the result -> `comfy-debug-preview` |

## Node names

Tables give the **registered type**. Pack conventions: essentials types end in
`+` (`SimpleMath+`), pysssss types end in `|pysssss`, bjornulf types start with
`Bjornulf_`, and Crystools types end in ` [Crystools]`. Read a node's inputs on
the instance at hand:

```bash
curl -s http://127.0.0.1:8188/object_info/RegexReplace | jq '.[].input'
```

## Math: which node?

| Need | Node |
|---|---|
| Any expression over up to 26 inputs, giving FLOAT, INT and BOOL | `ComfyMathExpression` (core) |
| An expression with `iif`, a random choice, an image's size, or another node's widget value | `MathExpression\|pysssss` |
| STRING to number | `ComfyNumberConvert` (core): FLOAT and INT outputs |
| Two expressions over the same inputs in one node | `SimpleMathDual+` |
| A value that follows a frame counter | `DreamLinear`, `DreamSineWave` (dream-project) |
| A list of FLOATs to a list of INTs, rounded | `Float to Int` (yvann) |
| Mirror a list of FLOATs inside its own range | `Invert Floats` (yvann) |

### `ComfyMathExpression`

Inputs are `a` to `z`; in API JSON they are `values.a`, `values.b`, and so on.
Functions: `sum`, `min`, `max`, `abs`, `round`, `pow`, `sqrt`, `ceil`, `floor`,
`log`, `log2`, `log10`, `sin`, `cos`, `tan`, `int`, `float`. Comparisons,
`and`/`or` and `x if cond else y` work too.

```
int(sqrt(a * 1e6 * b) / 8) * 8      a = megapixels, b = aspect ratio
```

### Expression dialects differ

| Node | Inputs | Functions |
|---|---|---|
| `ComfyMathExpression` | a-z | listed under its own heading |
| `MathExpression\|pysssss` | a, b, c | `round`, `ceil`, `floor`, `min`, `max`, `sqrt`, `int`, `iif`, `randomint`, `randomchoice`; also `a.width` and `NodeName.widget` |
| `SimpleCalculatorKJ` | a-k | `abs`, `round`, `min`, `max`, `pow`, `sqrt`, `sin`, `cos`, `tan`, `log`, `log10`, `exp`, `floor`, `ceil` |
| `SimpleMath+` | a, b (c in newer versions) | `min`, `max`, `round`, `sum`, `len`; **no** `sqrt`, `abs`, `int` or `float` |

None of them imports Python modules: `np.sqrt` and `math.pi` fail everywhere.
`SimpleMathFloat+` and `SimpleMathInt+` are plain number widgets, not
expressions.

## Strings

| Need | Core node | Pack alternative |
|---|---|---|
| Join two strings with a delimiter | `StringConcatenate` | `JoinStrings` (kjnodes) |
| Join many strings | `StringFormat` | `JoinStringMulti` (kjnodes), `Bjornulf_CombineTexts` |
| Template with padding, such as `{a}_{b:04d}` | `StringFormat` | |
| Replace literal text | `StringReplace` | |
| Replace by regex | `RegexReplace` | `StringFunction\|pysssss` |
| Extract by regex | `RegexExtract` | |
| Trim, change case, substring, length | `StringTrim`, `CaseConverter`, `StringSubstring`, `StringLength` | |
| Split on a delimiter | none | `TextSplitByDelimiter` (mixlab, returns a list), `DreamStringTokenizer` (returns one token by index) |
| Pick a random line | none | `Bjornulf_RandomLineFromInput` |
| Number the lines | none | `Bjornulf_AddLineNumbers` |
| Tidy the commas and spaces in a tag list | none | `StringFunction\|pysssss` with `tidy_tags` = `yes` |

`RegexReplace` uses Python `re`. To strip a file extension: `regex_pattern`
`\.(png|jpe?g|webp)$`, empty `replace`.

`StringFunction|pysssss` takes `text_a` (source), `text_b` (find) and `text_c`
(replacement). It treats `text_b` as a regex **only** when it is wrapped in
slashes, as in `/\.(png|jpg)$/`.

## Type conversion

| Node | Output | On input that is not a number |
|---|---|---|
| `ComfyNumberConvert` (core) | FLOAT, INT | raises an error |
| `Bjornulf_AnythingToInt`, `Bjornulf_AnythingToFloat` | INT / FLOAT | returns 0 without a message |
| `PreviewAny` (core), `Bjornulf_AnythingToText`, `SomethingToString` (kjnodes) | STRING | n/a |
| `WidgetToString` (kjnodes) | STRING | reads one widget (`widget_name`) of the node with a given `id` or `node_title` |

Both number converters turn `"3.7"` into INT 3.

## Primitives & sliders

Constants, sliders, seeds and ranges: [references/primitives-and-sliders.md](references/primitives-and-sliders.md).

## JSON & lists

Reading a JSON value, building and indexing lists, saving text: [references/json-and-lists.md](references/json-and-lists.md).

## Recipes

[references/recipes.md](references/recipes.md): resolution from megapixels and
aspect, a filename from the source image's name, joined trigger words, a CFG
sweep.

## Gotchas

[references/gotchas.md](references/gotchas.md): filename tokens that are not
replaced, silent zeros, stripped newlines.

## Cross-refs

- `comfy-conditionals`: turning a computed value into a predicate.
- `comfy-debug-preview`: showing an intermediate result.
- `comfy-flow-control`: loops and switch selectors.
- `comfy-image-utils`: pixel arithmetic (`ImageBlend`, `MaskComposite`).
- `comfy-workflow-json`: filename conventions of an instance.
