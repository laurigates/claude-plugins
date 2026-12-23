# task-add — Ordered Work-Order Chains

Open this when filing work orders that must land in sequence.

## Sequential WOs: use `depends:` for ordered chains

For work orders that must land in sequence (e.g., WO-058 → 059 → 060),
set `depends:` on each downstream task to its predecessor's UUID (from
`task +LATEST uuids` right after adding it; a numeric ID can renumber first). When the predecessor closes with `task done`,
taskwarrior **automatically unblocks all dependents** — no manual
intervention needed (see `docs/task-tracking.md § Lifecycle`):

```bash
# WO-059 waits for WO-058
task add "WO-059: ..." bpid:WO-059 +wo project:myrepo depends:<uuid-058>

# WO-060 waits for both
task add "WO-060: ..." bpid:WO-060 +wo project:myrepo depends:<uuid-058>,<uuid-059>
```
