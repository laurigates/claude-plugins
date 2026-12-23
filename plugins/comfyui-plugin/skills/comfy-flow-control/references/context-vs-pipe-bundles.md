# ComfyUI flow control — Context vs Pipe Bundles

rgthree `Context` vs easy-use `pipeIn`/`pipeOut`: fields, editing, unpacking, and bridging. Entry point: [`../SKILL.md`](../SKILL.md).

| | rgthree Context | easy-use pipe |
|---|---|---|
| Wire type | `RGTHREE_CONTEXT` | `PIPE_LINE` |
| Create | `Context (rgthree)`, `Context Big (rgthree)` | `easy pipeIn`, or any easy-use loader |
| Fields | model, clip, vae, positive, negative, latent, images, seed; Big adds steps, step_refiner, cfg, ckpt_name, sampler, scheduler, clip size, text prompts, mask, control_net | model, pos, neg, latent, vae, clip, image, seed, plus loader settings |
| Override one field | Another `Context (rgthree)`: wire the old one to `base_ctx` and the new value to its input | `easy pipeIn` with the old pipe on `pipe`, or `easy pipeEdit` for prompts |
| Combine several | `Context Merge (rgthree)`: for each field the **last** connected context that has a value wins | none |
| Choose one of several | `Context Switch (rgthree)`: the **first** context that is not empty | a switch from the parent skill |
| Unpack | The outputs of any Context node | `easy pipeOut` |
| Best for | Model, clip and VAE shared across a large graph | easy-use samplers and loaders, which expect a pipe |

There is no converter between the two. To bridge, unpack one and repack it into
the other. `easy pipeIn` has no seed input, so the seed has to travel on its own
wire in that direction.
