# ComfyUI math & strings — Gotchas

Compute and string traps. Entry point: [`../SKILL.md`](../SKILL.md) § Gotchas.

- **`%date:...%` and `%Node.widget%` only work when typed into the widget of a
  core save node.** The browser replaces them when it queues. In a linked
  string, a prompt queued through the API, or a custom save node, they end up
  literally in the filename. The server itself replaces `%width%`, `%height%`,
  `%year%`, `%month%`, `%day%`, `%hour%`, `%minute%` and `%second%`, also in a
  linked string.
- **`SimpleMath+` gives a wrong result on an unknown function instead of
  naming it.** `sqrt`, `abs`, `int` and `float` are unknown to it. Use
  `ComfyMathExpression`.
- **The essentials nodes in the registry are older than those on GitHub.** The
  registry build of `SimpleMath+` has only `a` and `b`. Check `/object_info`.
- **`Bjornulf_AnythingToInt` and `Bjornulf_AnythingToFloat` return 0 on a
  failure.** Use `ComfyNumberConvert` when a bad value should stop the run.
- **`StringConstantMultiline` removes newlines** unless `strip_newlines` is off.
- **`JoinStringMulti` grows only on request**: set `inputcount` and press
  **Update inputs**. It skips inputs that are empty strings.
- **`JsonExtractString` reads top-level keys only.** `a.b` returns an empty
  string, without an error.
- **A failed expression stops the run**: the node is outlined in red, and the
  editor shows the exception message. The full traceback is in the server log.
