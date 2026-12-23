# ComfyUI debug & preview — Gotchas

Why a display, timer or logger shows nothing or changes the run. Entry point: [`../SKILL.md`](../SKILL.md) § Gotchas.

- **`TimerNodeKJ` pairs by wire, not by name.** Connect the `timer` output of the
  start node to the `timer` input of the stop node. A stop node without it fails.
  `name` is only a label.
- **`TimerNodeKJ.time` is an INT in milliseconds.**
- **`VRAM_Debug` frees memory as well.** `empty_cache` and `gc_collect` are on by
  default. Turn both off to measure without changing the run.
- **`Dream*ToLog` nodes only build a log entry.** Nothing is written until the
  entry reaches `DreamLogFile`, which also needs a `frame_counter`.
- **`Show any [Crystools]` logs only when `console` is on**, and displays only
  when `display` is on.
- **`Stats system [Crystools]` takes and returns a LATENT**, so it only fits on a
  latent wire.
- **`DisplayAny` may be missing although essentials is installed.** The registry
  build of the pack is older than the GitHub version that has it. `PreviewAny`
  is always there.
- **`Sleep` (kjnodes) holds up the whole queue**, because ComfyUI runs one prompt
  at a time.
- **Text appears when its node finishes**, not at the end of the run. A preview
  early in the graph is readable while the sampler is still working.
