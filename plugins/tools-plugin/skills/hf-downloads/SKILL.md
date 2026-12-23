---
name: hf-downloads
description: "Hugging Face model downloads without filling root disk — HF_HOME cache redirection, token/gated-repo auth, staging pattern. Use when downloading HF models, hf download errors, ENOSPC during downloads, or GatedRepoError/401s."
allowed-tools: Bash(hf download *), Bash(hf models *), Bash(df *), Bash(mkdir *), Bash(mv *), Bash(cp *), Bash(stat *), Read
created: 2026-07-05
modified: 2026-12-23
reviewed: 2026-12-23
---

# Hugging Face Downloads

Download Hugging Face models to a big disk without filling root, authenticate against gated repos, and verify transfers — the failure modes that make multi-GB `hf download` runs abort or 401.

Scoped to `huggingface_hub` / `hf`. For disk-full recovery in general — reclaiming space, hunting what filled the disk — use `macos-plugin:macos-disk-usage` instead.

## The Core Trap: Without `--local-dir` Everything Lands in `~/.cache`

`hf download <repo> <file>` stores the file under `$HF_HOME/hub`, by default
`~/.cache/huggingface/hub`. On a small root disk a multi-GB model ends in:

```
OSError: I/O error: IO Error: No space left on device (os error 28)
```

Two settings redirect it:

| Setting | What moves |
|---|---|
| `--local-dir /big/disk/staging` | The file, its `.incomplete` partial and its metadata (under `<local-dir>/.cache/huggingface/`) |
| `HF_HOME=/big/disk/hf-cache` | The hub cache (`$HF_HOME/hub`), the xet directory (`$HF_HOME/xet`) and the token file (see [Auth](#auth-the-token-file-moves-with-hf_home)) |

Set both. Older `hf_xet` releases also kept a chunk cache in `~/.cache/huggingface/xet`
during downloads, even with `--local-dir`; current ones use that directory for
uploads and logs only (`huggingface_hub` 2.8: 64 KB there after a 523 MB
download). `HF_HOME` covers the old behaviour too.

```sh
HF_HOME=/big/disk/hf-cache hf download <repo> <file> --local-dir /big/disk/staging
```

`HF_HOME` is a path, not a secret, so persist it by exporting in `.zshenv`/`.zshrc`, a mise `[env]` block, or a per-project `.envrc` (direnv).

## Listing a Repo's Files Before Downloading

The `<file>` argument is **required in practice**: `hf download <repo>` without it
fetches the **entire repo**, including any `demo/`, `examples/` or `obsolete/`
directories, without asking. Look first:

```sh
# Files in the repo (-R: every subdirectory)
hf models ls -R <repo>
# ...or from Python, where the installed CLI predates `hf models ls <repo>`
python3 -c "from huggingface_hub import HfApi; print('\n'.join(HfApi().list_repo_files('<repo>')))"

# What a given download would fetch, with sizes
hf download <repo> --include '*.safetensors' --dry-run

# Download only a subset by glob
hf download <repo> --include 'model.safetensors' --include '*.json' --local-dir /big/disk/staging
```

`--include` / `--exclude` accept glob patterns and compose (`--exclude 'demo/*' --exclude 'obsolete/*'` to keep everything else). Prefer naming the files you want over excluding the ones you don't.

## Two-Stage Staging Pattern

`hf download` preserves the repo's directory structure under `--local-dir`, which is rarely what you want at the destination. Stage first, then move only the file:

```sh
mkdir -p /big/disk/staging /big/disk/hf-cache
HF_HOME=/big/disk/hf-cache hf download <repo> <path/in/repo> --local-dir /big/disk/staging
mv /big/disk/staging/<path/in/repo> /destination/
rm -rf /big/disk/staging
```

**Never stage on `/tmp`.** `/tmp` is sometimes tmpfs (RAM-backed), and on installs that put `/` on a small SSD it fills root fast. Always stage on a disk you've verified with `df -h`. The Claude Code harness also writes Bash output files to `/tmp/claude-<uid>/`, so a full `/tmp` stops Bash entirely.

## Auth: The Token File Moves With `HF_HOME`

`hf auth login` and every read of the token use `$HF_HOME/token`, or
`~/.cache/huggingface/token` when `HF_HOME` is unset. Log in **without**
`HF_HOME` and download **with** it, and the download finds no token: gated files
fail with `GatedRepoError` (401) although `hf auth whoami` works in a shell that
does not set `HF_HOME`.

**Signature of this mismatch:** `model_info()` calls succeed (metadata is public), `LICENSE.md` fetches return 200, but `*.safetensors` fetches return 401.

Two fixes — prefer `HF_TOKEN` scoped to one command for ephemeral use, copy the file for persistent setups:

```sh
# Ephemeral: HF_TOKEN is read directly, bypassing the file lookup.
# Set it on the one command rather than exporting it into the shell.
export HF_HOME=/big/disk/hf-cache
HF_TOKEN="$(cat ~/.cache/huggingface/token)" hf download <repo> <file> --local-dir /big/disk/staging

# Persistent: copy the token into the HF_HOME location (or log in again with HF_HOME set)
cp ~/.cache/huggingface/token "$HF_HOME/token"
```

## Gated Repos: Three Independent Conditions

All three must be true to download a gated file:

1. The HF **account** has clicked "Agree and access repository" on the repo's web page.
2. The **token** in use belongs to that same account.
3. The token was **issued after** (or refreshed after) the access was granted. Some HF setups cache permissions at issue time, so a pre-existing token may not pick up newly-granted gated access.

Diagnostic page: <https://huggingface.co/settings/gated-repos> lists every gated repo the **logged-in account** has touched, with status (`Accepted` / `Pending` / `Rejected`). If the repo isn't listed, the "Agree" click landed on the wrong account. `gated: auto` in the API just means the gate auto-approves on click — it does **not** mean the gate is approved for **you**.

**`api.model_info(<gated-repo>)` is not a reliable access probe** — it returns metadata regardless of whether the token can download the actual files. To check real download access, HEAD the file URL with the token (see REFERENCE.md for the script). If the gating page shows `Accepted` but the HEAD returns 401/403, the token is stale: regenerate at <https://huggingface.co/settings/tokens>, `hf auth login` with the new token, and copy it to `$HF_HOME/token` if `HF_HOME` is set.

## Pre-Download Size Check

`hf download <repo> <file> --dry-run` prints the size. The staging disk needs that much free. A `mv` to another filesystem needs it again at the destination; a `mv` within one filesystem is a rename and needs nothing extra.

## Background Downloads

Multi-GB downloads should run via Bash `run_in_background: true`. The harness notifies on completion — do not poll. After completion, move staged files into place, remove the staging dir, and **verify sizes** against the size the dry run or the HEAD probe in REFERENCE.md reports:

```sh
stat -c '%s' /destination/<file>   # macOS: stat -f '%z'
```

`hf download` exiting with code 1 **while the `.safetensors` files are on disk at full size** usually means the **post-download cache cleanup** ran out of root disk, not that the transfer failed. Verify file sizes before re-downloading.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Redirect all cache to the big disk | `HF_HOME=/big/disk/hf-cache hf download <repo> <file> --local-dir /big/disk/staging` |
| List repo files | `hf models ls -R <repo>` |
| Size before downloading | `hf download <repo> <file> --dry-run` |
| Bypass token-location lookup | `HF_TOKEN="$(cat ~/.cache/huggingface/token)" hf download <repo> <file> ...` |
| Verify final size vs Content-Length | `stat -c '%s' /destination/<file>` |
| Confirm staging disk has room | `df -h /big/disk` |

For the gated-access HEAD probe and an exact byte count, see [REFERENCE.md](REFERENCE.md).

## Related

- `macos-plugin:macos-disk-usage` — general disk-full forensics and space recovery
