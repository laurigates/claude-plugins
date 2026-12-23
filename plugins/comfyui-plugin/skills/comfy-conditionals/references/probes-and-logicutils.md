# ComfyUI conditionals — Probes, Logicutils, Auto-Queue Stop

Null / empty / type probes, the `comfyui-logicutils` gates, and stopping repeated queueing from a predicate. Entry point: [`../SKILL.md`](../SKILL.md).

## Null / empty / type probes

| Type | Inputs | BOOLEAN is True when |
|---|---|---|
| `easy isNone` | `any` (required) | the value is None, `""`, `0` or `False` |
| `ImpactIfNone` | `signal`, `any_input` (both optional) | `any_input` is present; `signal` passes through |
| `easy isMaskEmpty` | `mask` | every mask pixel is 0 |
| `ImpactIsNotEmptyMask` | `mask` | any mask pixel is not 0 |
| `ImpactIsNotEmptySEGS` | `segs` | the detector returned at least one segment |
| `easy isFileExist` | `file_path`, `file_name`, `file_extension` | the joined path is a file |
| `easy isSDXL` | `optional_pipe` or `optional_clip` | the text encoder is an SDXL one; it does not take a MODEL |

`ImpactIsNotEmptyMask` and `ImpactIsNotEmptySEGS` feed `easy blocker` directly,
without a NOT in between.

## Logicutils

| Type | Behaviour |
|---|---|
| `LogicGateCompareString` (title "AContainsB(String)") | `re.search(regex, input2)`; the pattern goes in `regex`, the text in `input2` |
| `LogicGateCompare` (title "ABiggerThanB") | `input1 > input2` only |
| `LogicGateAnd`, `LogicGateOr`, `LogicGateInvertBasic` | Python truthiness on any type; the invert output is untyped |
| `LogicGateBitwiseAnd` / `Or` / `Xor` / `Not` / `Shift` | integer bit operations |

## Stopping auto-queue

`ImpactConditionalStopIteration` takes a BOOLEAN `cond`. When it is True the
node tells the browser tab to stop re-queueing, i.e. it turns off Run (Instant)
or Run (On Change). It does not end a detector loop, a loop node or the
current run, and it has no effect on a prompt queued through the API.
