# Linux Disk Usage: Troubleshooting

Symptom table for [SKILL.md](../SKILL.md). The destructive steps are described
in words on purpose: run them only after the user agrees.

| Symptom | Cause | Fix |
|---------|-------|-----|
| `uv cache clean` (or a uv prune) waits on the cache lock and retrying never helps | Both take an exclusive lock; every process started with uvx, uv run or uv tool run holds a shared lock for its whole lifetime (intended: [astral-sh/uv#19317](https://github.com/astral-sh/uv/issues/19317)). A stdio MCP server started through uvx blocks the purge for as long as its client session runs | Find the holders with `pgrep -af uvx` and `pgrep -af 'uv (tool )?run'`. With the user's go-ahead, stop only those processes, rerun, and tell the user to restart the apps that launched them |
| Considering `--force` to get past that lock | A forced uv cache prune deletes every cached environment (`environments-v2/`), including the ones running uvx processes execute from | Do not force it while tools run. `uv cache clean --force <pkg>` removes only that package's wheels and archives left unreferenced, and leaves the environments alone |
| Removing an old Go toolchain folder fails with `Permission denied` under `pkg/mod` | Go writes module caches read-only (asdf's `installs/golang/*/packages/pkg/mod`, an old `GOPATH`) | Make the tree writable first (chmod -R u+w on the folder), then remove it. For the active Go, `go clean -modcache` handles it |
| `idf_tools.py uninstall` would remove tools another ESP-IDF checkout needs | It considers only the checkout it runs from | Collect the `recommended` versions from each checkout's `tools/tools.json` (recipe below the table) and delete only versions in none of them. `~/.espressif/dist` (downloads) is always safe; `python_env/idf<X.Y>_*` goes when no checkout is on that IDF version |

The recommended ESP-IDF tool versions of one checkout:

```sh
jq '.tools[] | {name, v: [.versions[] | select(.status=="recommended") | .name]}' tools/tools.json
```
