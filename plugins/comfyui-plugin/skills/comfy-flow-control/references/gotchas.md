# ComfyUI flow control — Gotchas

Routing traps that silently pick the wrong input, run an unwanted branch, or drop a value. Entry point: [`../SKILL.md`](../SKILL.md) § Gotchas.

- **A linked input hides its widget.** With a link on `ComfySwitchNode.switch`,
  the widget value is ignored, whatever it shows.
- **An unwired side of `ComfySwitchNode` gives None**, without an error at the
  switch. The next node fails instead.
- **Selectors are typed.** A FLOAT or INT link into a BOOLEAN selector rejects
  the prompt with `return_type_mismatch`. `SimpleMathCondition+` returns INT and
  FLOAT, so it cannot drive a switch; the `BOOL` output of
  `ComfyMathExpression` can.
- **A blocked path blocks whatever it joins.** Every node with a blocker on an
  executed input is skipped, output nodes and `PreviewBridge` included. Rejoin
  with a lazy switch that selects the live side.
- **`Context Switch` picks the first non-empty context, `Context Merge` the last
  value.** Swapping one for the other reverses the precedence.
- **Broadcasts do not exist in the API.** The server never sees
  `Anything Everywhere` links, so an API prompt built from workflow JSON by a
  script lacks them. Export from the browser, or convert to real links first.
- **Large loops are large prompts.** Every iteration is a copy of the body with
  its own outputs in memory, so a long loop over images costs RAM on the
  server.
