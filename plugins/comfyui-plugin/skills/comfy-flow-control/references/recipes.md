# ComfyUI flow control — Recipes

Worked routing graphs. Entry point: [`../SKILL.md`](../SKILL.md) § Recipes.

## Toggleable LoRA stack

```
UNETLoader ─► Power Lora Loader (rgthree) ─► sampler chain
              (one row per LoRA: on/off, name, strength)
```

- "Toggle All" on the node switches every row at once.
- A disabled row is not loaded, so leaving it in the stack costs nothing.
- To drive one LoRA from a BOOLEAN in the graph, use `ComfySwitchNode`:
  `on_true` = the output of `LoraLoaderModelOnly`, `on_false` = the model that
  feeds that loader.

## Optional upscale pass

```
image ─┬─► upscale chain ─► on_true  ┐
       └──────────────────► on_false ┴─► ComfySwitchNode ─► SaveImage
                    PrimitiveBoolean ─► switch
```

The switch is lazy, so with the boolean off no node of the upscale chain runs,
its model loader included. The files that the chain names must still exist,
because the unselected branch is validated.

## Turn broadcast wires into real links

Before sharing a workflow that uses `Anything Everywhere`, or running it
through a script:

1. Right-click the canvas to show the broadcast links and check them.
2. Right-click the canvas and choose **Convert all UEs to real links**, or
   **Convert to real links** on a single node.
3. Delete the broadcasters that no longer send anything.
