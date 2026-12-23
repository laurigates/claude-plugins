# ComfyUI conditionals — Gotchas

Predicate traps that produce a wrong branch without an error. Entry point: [`../SKILL.md`](../SKILL.md) § Gotchas.

- **Float equality is exact in every compare node**, including
  `SimpleComparison+`: `0.1 + 0.2 == 0.3` is False. Compare the distance
  instead: `abs(a - b) < 0.0001` in `ComfyMathExpression`.
- **`easy isNone` is True for more than None**: an empty string, `0`, `0.0` and
  `False` count too. Its input is required, so an unwired socket fails
  validation instead of returning True.
- **`ImpactIfNone` tests `any_input`, not `signal`.** It returns `signal`
  unchanged plus a BOOLEAN that is True when `any_input` is **present** (the
  opposite sense of `easy isNone`). Both inputs are optional, so it is the probe
  for "is this socket wired".
- **An easy-use pipe is never None once it exists.** Unpack it with
  `easy pipeOut` and probe the field you need.
- **`easy isFileExist` is cached like any other node.** Its inputs are only the
  path strings, so a second run with the same strings can reuse the old answer
  after the file appeared or vanished. Relative paths resolve against the
  server's working directory; pass an absolute path.
- **A lazy branch is still validated.** `LoadImage` with a missing file rejects
  the whole prompt ("Invalid image file") even when it sits on the branch that
  would not run.
- **Regex predicates search, they do not match the whole string.** `RegexMatch`
  and `LogicGateCompareString` are True on a partial hit; anchor with `^…$` when
  you mean equality. Python `re` has no `\Q…\E`; for literal text use
  `StringContains`.
- **`easy mathString` "a MATCH REGEX(b)" is anchored at the start** (`re.match`)
  and returns False on an invalid pattern.
