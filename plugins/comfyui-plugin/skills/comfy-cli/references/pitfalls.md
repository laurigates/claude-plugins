# comfy CLI — Pitfalls

Failure modes of the `comfy` CLI beside a service-managed install, each with its symptom and fix. Entry point: [`../SKILL.md`](../SKILL.md) § Pitfalls.

## Pitfalls

- **`comfy run` returns before the workflow finishes.** It queues the prompt,
  prints a prompt id and exits 0. Pass `--wait` to block until it ends (what
  older versions did), or follow the id with `comfy jobs watch <prompt-id>`.
- **`comfy run --timeout` is not a wall-clock limit.** It bounds how long the
  server may stay silent, 120 seconds by default. A slow sampler step or model
  load can exceed that; raise it.
- **`comfy run` targets the server it resolves**: `--host`/`--port`, else a
  background server the CLI started earlier, else `127.0.0.1:8188`. Pass
  `--port` for a server on another port, or when an old background record
  exists (`comfy env` shows it).
- **A failed `comfy node install` can exit 0.** Add `--exit-on-fail` in
  scripts.
- **`comfy node install <node-id>` 404s with `Node 'X@unknown' not found` for
  newly published nodes.** The default channel checks the
  Manager's cached node list, which is rebuilt on a separate
  cadence from the comfy registry itself. A node id that this list does not
  have yet is not found. Workaround: `comfy node registry-install <node-id>`
  (hidden subcommand) downloads the published `node.zip` straight from
  `cdn.comfy.org` via the registry API at
  `api.comfy.org/nodes/<id>/versions` — same artifact, bypasses the
  curated list. Use this for your own packs right
  after `comfy node publish`.
- **`NodeVersionStatusPending` transitions to `Active` automatically.**
  Every published version is held as `Pending` until the (private)
  automated security scan finishes — no publisher action required, just
  wait (observed ≤ a few hours). Check status with
  `curl -s 'https://api.comfy.org/nodes/<id>/versions' | jq '.[] | {version,status}'`.
  A Pending update of a node the Manager already lists installs normally with
  `comfy node install`; a new node needs `comfy node registry-install`.
- **`NodeVersionStatusFlagged` does NOT auto-clear** (distinct from
  Pending). The scan flagged the version, but it **stays installable**:
  `/nodes/<id>/install` returns the newest non-**Banned** version, Flagged
  included (measured for Flagged and Banned; a Deleted version is expected to
  be skipped too). A `NodeVersionStatusBanned` version makes installs fall back
  to an older one; a `NodeVersionStatusDeleted` version is expected to do the
  same, not yet verified against `/install`. Reasons are readable via
  `?include_status_reason=true` on the versions endpoint. Republishing
  re-runs the scan; flags can be false positives (an identical change
  flagged some packs of one publisher but not their siblings). Full
  publishing/status playbook: `comfyui-plugin:comfy-registry-lifecycle` § Version status.
- **A green `comfy node publish` can still ship a broken tarball.** For
  TS-built packs the registry `node.zip` shipped an empty `web/dist/`
  (dead frontend) for weeks despite passing runs — root cause was
  `publish-node-action@v1` lacking `skip_checkout`. Always verify by
  downloading the `node.zip` from the version's `downloadUrl` and checking
  for `web/dist/index.js`. See `comfyui-plugin:comfy-registry-lifecycle` § The empty-`web/dist` publish trap.
- **Restart is not automatic.** `comfy node install/update/uninstall` modifies
  `custom_nodes/` but does not signal the running server. New nodes don't
  load until ComfyUI restarts. For a system service that needs `sudo`, so ask
  the user to run `sudo systemctl restart comfyui.service`.
- **`comfy model download` needs to be told the folder.** `--type loras` saves
  into the folder the running ComfyUI scans for that type (including
  `extra_model_paths`), else `<workspace>/models/loras`. For a layout with
  subfolders, use `--relative-path models/loras/<family>` instead; the two
  options exclude each other. `--filename` sets the name.
- **`comfy model remove`** physically deletes files. If a workflow still
  references the model, it crashes on next run. Prefer `mv` to a backup dir
  for anything you might want back.
- **Updating comfy-cli.** `comfy update cli` upgrades the copy that is running.
  With a `uv tool` install, use `uv tool upgrade comfy-cli`; with pipx,
  `pipx upgrade comfy-cli`. A `pip install --upgrade comfy-cli` into another
  interpreter does not change the `comfy` on `PATH`. Check with
  `comfy --version`.
- **The Manager installs into the Python the CLI resolves.** The order is
  `$VIRTUAL_ENV`, `$CONDA_PREFIX`, `<workspace>/.venv`, `<workspace>/venv`,
  then comfy-cli's own interpreter. Packages land in the wrong place when
  another environment is active in the shell, or when ComfyUI's venv lives
  outside the workspace. Symptom: `comfy node install/update/fix` reports
  success, the pack still fails with `ModuleNotFoundError`, and the package is
  missing from `<comfyui-venv>/bin/python -m pip list`. Fix: deactivate the
  other environment, or run the command with
  `VIRTUAL_ENV=<comfyui-venv> comfy node fix <name>`. Older comfy-cli versions
  always used their own interpreter.
- **Old diffusers/peft break under transformers 5.x.** ComfyUI core asks for
  `transformers>=4.50.3` with no upper bound, so any pip re-resolve may pull
  5.x, which removed `HybridCache` and `FLAX_WEIGHTS_NAME`. `peft<0.18` and
  diffusers up to 0.35 import those at the top level, so packs built on them
  fail with
  `ImportError: cannot import name 'HybridCache' from 'transformers'`.
  Fix: `pip install --upgrade diffusers peft` in ComfyUI's venv. Only when a
  pack pins an old diffusers or peft, cap the other side instead:
  `pip install 'transformers>=4.50.3,<5'`.
- **ComfyUI-Manager-installed packs are tarball snapshots, not git
  clones.** The Manager pulls registry zip/tarballs and unpacks into
  `custom_nodes/<name>/`, with no `.git` directory. So `git pull` /
  `git log` won't work, and the version is pinned to whatever the
  registry served at install time — often weeks behind upstream master.
  Before patching a pack's source, check upstream: a closed issue with a
  recent release tag may already contain the fix. Quick recipes:

    ```sh
    # See current upstream of one file without cloning
    gh api repos/<owner>/<repo>/contents/<path> --jq '.content' | base64 -d

    # Install/upgrade pack from upstream, keeping the old copy to compare
    mkdir -p ../pack-backup && mv custom_nodes/<dir-name> ../pack-backup/
    git -C custom_nodes clone https://github.com/<owner>/<RepoName>
    ./.venv/bin/python -m pip install -r custom_nodes/<RepoName>/requirements.txt
    ```

  After a fresh clone, the dir name is the GitHub repo's CamelCase form
  (e.g. `ComfyUI-Thumbnails`), not Manager's lowercase form. That can
  matter — see the next pitfall.
- **Custom-node JS hardcodes the GitHub CamelCase dir name in relative
  imports.** ComfyUI serves a pack's `web/` at
  `/extensions/<dir-name>/...`, where `<dir-name>` is the on-disk
  directory. Many packs' JS does `import "../../<RepoName>/js/foo.js"`
  with the GitHub CamelCase name — fine for a fresh `git clone`, broken
  when ComfyUI-Manager normalized the dir to lowercase. Symptom: console
  errors on relative imports / `[vite:preloadError]` / 404s on the
  pack's own JS in the network tab. Fix: rename the dir to match the JS
  imports (`mv custom_nodes/<lower> custom_nodes/<RepoName>`), then
  restart the service. (Do not also fix the JS — upstream churns it.)
- **Reading the right service boot in `journalctl`.** `journalctl -u
  comfyui.service -b` is *system* boot, not service restart — every
  ComfyUI run since the last reboot is in there. Filter to the current
  service run by `MainPID`:

    ```sh
    PID=$(systemctl show comfyui.service -p MainPID --value)
    journalctl _PID=$PID --no-pager
    ```

  Or `--since "$(systemctl show comfyui.service -p ActiveEnterTimestamp
  --value | cut -d' ' -f2-)"` if filtering by date. The `-b` form will
  silently match the *first* "Import times for custom nodes:" block,
  which is whichever ComfyUI run came first after the last reboot — a
  trap when comparing pre/post update.
