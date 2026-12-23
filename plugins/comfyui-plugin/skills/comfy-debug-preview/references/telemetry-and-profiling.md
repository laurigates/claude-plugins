# ComfyUI debug & preview — Telemetry and Profiling

Memory and time measurements, and finding a slow node. Entry point: [`../SKILL.md`](../SKILL.md).

| Node | Reports |
|---|---|
| `VRAM_Debug` (kjnodes) | Free VRAM before and after its own cleanup, as `freemem_before` and `freemem_after` |
| `TimerNodeKJ` (kjnodes) | Milliseconds between a start and a stop node |
| `Stats system [Crystools]` | Memory use when it runs; sits on a LATENT wire |

Crystools also adds a live CPU, RAM, GPU and VRAM monitor to the editor's top
bar. It needs no node in the graph.

Without any pack, `GET /system_stats` returns total and free RAM and VRAM:

```bash
curl -s http://127.0.0.1:8188/api/system_stats | jq '{ram: .system.ram_free, gpus: [.devices[] | {name, vram_free, vram_total}]}'
```

## Finding the slow node

1. Watch a run in the editor: the running node is highlighted, with its progress.
2. Put a `TimerNodeKJ` pair around the suspect.
3. The server log gives only the total ("Prompt executed in … seconds"), not the
   time per node.
4. Run twice. The first run includes loading models from disk. On the second one,
   change the seed, otherwise cached nodes are skipped and look fast.

Do not add `Sleep` to "give the GPU time". Nodes run one after another, so it
only makes the run longer.
