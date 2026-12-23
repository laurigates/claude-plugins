# comfy CLI — Recipes

Step-by-step command sequences for the multi-step `comfy` tasks: importing a workflow with unknown nodes, headless runs, a safe mass node update, bisecting a startup `IMPORT FAILED`, and reinstalling deps after a venv rebuild. Entry point: [`../SKILL.md`](../SKILL.md) § Recipes.

## Recipes

### Importing a workflow with unknown custom nodes

When a downloaded workflow references nodes that aren't installed, the page
shows red boxes on load. Instead of hunting through ComfyUI-Manager:

```sh
comfy node install-deps --workflow user/default/workflows/<topic>/<file>.json
# Then ask the user to:
#   sudo systemctl restart comfyui.service
```

Restart is required so the new nodes import. `--workflow` accepts both
`.json` and embedded-metadata `.png` exports.

### Running a workflow headlessly

`comfy run` takes a UI workflow file or an API-format export (File → Export
(API) in the editor). It converts a UI file itself, subgraphs included.

```sh
comfy run --workflow path/to/workflow.json --print-prompt   # convert only, runs nothing
comfy run --workflow path/to/workflow.json --wait --timeout 600
```

Without `--wait` the command exits as soon as the prompt is queued. `--timeout`
is the longest silence allowed from the server, not the total run time.

The default target is `127.0.0.1:8188`; add `--host`/`--port` for another. The
command prints a `/view` URL per output file, and the files are in the server's
`output/` as usual.

### Safe mass node update

Bulk updates frequently break a workflow somewhere, and each pack's
`requirements.txt` can move shared packages. The Manager installs a pack's
requirements without a constraints file, so check the venv after the update and
restore the stack from the constraints.

The constrained pip procedure (steps 2, 4, 6 and 7) was run on an install with
about 100 packs in 2026-11: the venv diff was exactly the core bumps plus the one
package a pack added, and torch, numpy and transformers did not move.

```sh
# 1. Snapshot for rollback
mkdir -p snapshots
STAMP=$(date -I)
comfy node save-snapshot --output "snapshots/$STAMP-pre-update.json"

# 2. Record the venv before anything moves:
#    - pins.txt: a pip constraints file holding the GPU/numeric stack at its
#      installed versions. transformers gets an upper bound at its installed
#      major rather than an exact pin, so a core bump can still move it within
#      that major (see Pitfalls: old diffusers/peft under transformers 5.x).
#    - freeze-before.txt: the whole venv, for the diff in step 7.
#    - every pack's requirements.txt, copied aside for the diff in step 6.
.venv/bin/python -m pip freeze > "snapshots/$STAMP-freeze-before.txt"
grep -iE '^(torch|torchvision|torchaudio|triton|numpy)==' \
  "snapshots/$STAMP-freeze-before.txt" > pins.txt
TF_MAJOR=$(grep -oE '^transformers==[0-9]+' "snapshots/$STAMP-freeze-before.txt" | grep -oE '[0-9]+$')
[ -z "$TF_MAJOR" ] || echo "transformers<$((TF_MAJOR + 1))" >> pins.txt
REQ_OLD="snapshots/$STAMP-requirements"
mkdir -p "$REQ_OLD"
for req in custom_nodes/*/requirements.txt; do
  cp "$req" "$REQ_OLD/$(basename "$(dirname "$req")").txt"
done

# 3. The user stops the service (needs sudo)
#    sudo systemctl stop comfyui.service

# 4. Update core (core deps are expected to move; pins.txt holds the stack)
git -C <comfyui-root> pull --ff-only
.venv/bin/python -m pip install -r requirements.txt -c pins.txt

# 5. Update every custom node. Its own pip step ignores pins.txt.
comfy node update all

# 6. Install only the requirement lines each pack changed or added, under the
#    constraints. This also pulls back a pinned package that step 5 moved. A pack with no old copy (newly
#    installed) diffs against an empty file, so all of its lines count.
for req in custom_nodes/*/requirements.txt; do
  pack=$(basename "$(dirname "$req")")
  old="$REQ_OLD/$pack.txt"
  [ -f "$old" ] || old=/dev/null
  changed=$(comm -13 \
    <(grep -vE '^[[:space:]]*(#|$)' "$old" | sort -u) \
    <(grep -vE '^[[:space:]]*(#|$)' "$req" | sort -u))
  [ -n "$changed" ] || continue
  echo ">>> $pack"
  printf '%s\n' "$changed" | tee "$REQ_OLD/$pack.changed.txt"
  .venv/bin/python -m pip install -r "$REQ_OLD/$pack.changed.txt" -c pins.txt \
    || echo "!!! $pack: install failed; resolve this pack by hand"
done

# 7. Diff the venv. Expect only the core bumps plus what step 6 printed;
#    torch, torchvision, torchaudio, triton, numpy and transformers must not
#    appear. If one does, roll back with the snapshot.
.venv/bin/python -m pip freeze > "snapshots/$STAMP-freeze-after.txt"
diff "snapshots/$STAMP-freeze-before.txt" "snapshots/$STAMP-freeze-after.txt"
#    Pinned packages moved by step 5 and not pulled back by step 6:
#    .venv/bin/python -m pip install -r pins.txt

# 8. Re-apply any local patches to packs; the update replaced them

# 9. The user starts the service
#    sudo systemctl start comfyui.service
```

Steps 2 and 6 replace a blind `pip install -r` over every pack's
`requirements.txt`. The block is one shell session: run it as a script, or
carry `STAMP` and `REQ_OLD` over by hand. Pack requirement files commonly list unpinned `torch`,
`torchvision`, `numpy` and `transformers`, so an unconstrained loop can swap
the torch/CUDA build, pull `numpy>=2.2` (which breaks `numba`), or pull
transformers 5.x. Under `-c pins.txt`, a pack that needs a different version
of a pinned package makes pip fail instead of moving the stack; step 6
reports the pack and continues. The `grep` in step 2 matches only
`name==version` lines, so a torch installed from a local wheel
(`torch @ file://…`) is not pinned until you add it to `pins.txt` by hand.

The snapshot records every pack's version or commit, the core ComfyUI commit
and the venv's pip packages. A plain `restore-snapshot` rolls back **only the
packs**. The pip packages need the three `--pip-*` flags (torch, torchvision,
torchaudio and `nvidia-*` are skipped even then), and the core commit is reset
by hand:

```sh
comfy node restore-snapshot snapshots/<date>-pre-update.json \
  --pip-non-url --pip-non-local-url --pip-local-url
git -C <comfyui-root> reset --hard <pre-update-sha>
```

After restart, verify health with the PID-filtered journal query (see
"Reading the right service boot in journalctl" pitfall).

### Bisecting a startup `IMPORT FAILED`

Some packs fail on every startup without breaking anything else, so compare
with the import table of an earlier boot first. If a **new** pack is breaking
ComfyUI, stop the service (bisect starts its own ComfyUI on the same port), then:

```sh
comfy node bisect start                 # launches ComfyUI with half of the packs
# test, stop that ComfyUI with Ctrl+C, then record the result:
comfy node bisect bad                   # the failure reproduced
comfy node bisect good                  # it did not
# Each answer launches the next half. The session ends when one pack is left.
comfy node bisect reset                 # abort early and re-enable the packs
```

Every step launches ComfyUI in the foreground and blocks, so run it in a
terminal of its own. Pass launch options after `--`:
`comfy node bisect start -- --port 8189`. The state is `bisect_state.json` in
the current directory: run every step from the same one.

### Reinstalling a node's deps after a venv rebuild

If a venv upgrade or a full recreate leaves a custom node missing its Python
deps:

```sh
comfy node fix <node-name>             # one node
comfy node fix all                     # every installed node
```

This re-runs each node's `requirements.txt` against the current `.venv/`.
Faster than reinstalling the node itself, which clones the repo again.
