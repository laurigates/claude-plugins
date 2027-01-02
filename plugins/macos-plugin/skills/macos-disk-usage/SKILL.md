---
name: macos-disk-usage
description: macOS disk-usage forensics and space recovery on APFS. Use when df reports a disk near-full, hunting what's eating space, reclaiming OrbStack/Docker, or pruning caches and local snapshots.
user-invocable: false
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/scripts/scan-suspects.sh *), Bash(uname *), Bash(df *), Bash(du *), Bash(diskutil *), Bash(tmutil *), Bash(docker system df *), Bash(docker volume ls *), Bash(brew *), Bash(go *), Bash(pip *), Bash(uv cache *), Bash(dust *), Bash(dua *), Bash(gdu *), Bash(ncdu *), Bash(mise *), Bash(find *), Bash(uv *), Bash(grep *), Bash(head *), Bash(ls *), Bash(jq *), AskUserQuestion, Read, Grep, Glob, TodoWrite
created: 2026-06-21
modified: 2027-01-02
reviewed: 2026-12-23
---

# macOS Disk Usage & Space Recovery

## When to Use This Skill

| Use this skill when... | Use something else when... |
|------------------------|----------------------------|
| `df` reports a volume near-full and you need the honest figure | A Linux disk is full — use `linux-plugin:linux-disk-usage` |
| Hunting "what's eating my disk" on macOS | General process forensics — use `ps`/`top` directly |
| Reclaiming space from OrbStack/Docker, caches, or local snapshots | A GUI hang/freeze occurred — see `macos-incident-postmortem` |
| `du` totals and free space disagree (purgeable snapshots, or CoW clones) | `launchservicesd` DB bloat specifically — see `launchservices-health` |
| Deleting a big tree freed far less than `du` promised | — |

## Platform Guard

This skill is **macOS-only**. APFS containers, `diskutil apfs`, `tmutil` local snapshots, and BSD `du` block-counting are Darwin-specific. Refuse to act if `uname -s` is not `Darwin`.

```bash
test "$(uname -s)" = "Darwin" || { echo "macos-plugin: not Darwin, refusing"; exit 1; }
```

This skill **cross-references, does not duplicate**, `linux-plugin:linux-disk-usage`, which ships a copy of `scripts/scan-suspects.sh`; port scanner fixes to both. The APFS / Time Machine / OrbStack angle below is the macOS-specific complement.

## Core Expertise

The single most-important macOS fact: **APFS shares free space across every volume in a container.** A per-volume `Capacity %` is therefore misleading: it is that volume's own use over itself plus the shared free space, so the small sealed system volume at `/` can read low on a nearly full disk, and a volume can read **99%** while the container has tens of GB free. Trust the `Avail` column (or `diskutil apfs list`), never the `Capacity %`, or the investigation goes down the wrong path before it starts.

The second fact: **`du` lies about reclaimable space.** `tmutil` local snapshots hold purgeable space that `du` never counts, so `du` totals and reported free space can disagree by tens of GB. Check snapshots first when the numbers don't reconcile.

The third fact: **`du` also over-counts in the other direction — copy-on-write clones.** APFS reports a cloned file at *full* `st_blocks` even though its blocks are shared and cost nothing, so a `du` total can far exceed what deleting the tree would actually free. This is not fixable by switching tools: `dust`, `gdu`, and `ncdu` all read `st_blocks` and double-count identically. See [CoW clones](references/cow-clones.md).

## Step 1: Measure honestly (built-in CLI)

```bash
# Trust Avail, NOT Capacity % — APFS shares free space container-wide
df -h /

# The container's real free space, per-volume roles, and snapshot count
diskutil apfs list

# Top-level consumers, one level deep, staying on one filesystem (-x)
du -hx -d1 / 2>/dev/null | sort -h
du -hx -d1 ~ 2>/dev/null | sort -h
```

**Leave `/System` out of a whole-disk breakdown.** `du -skx /System` descends into the data volume under `/System/Volumes/Data` (both report the same device number, so `-x` does not stop there) and double-counts everything. Size `/Applications`, `/Library`, `/private/var`, `/opt/homebrew` and the home folder instead.

**Read `df` right before each cleanup step, not once at the start.** Other processes keep writing during a session, so a delta against an old baseline misattributes the change.

BSD `du` counts **allocated blocks**, so it reports the real on-disk size of sparse files (e.g. OrbStack's `data.img.raw` reads its true 33 GB, not its apparent size). Trust the number *for sparse files* — but not as a general rule: allocated blocks are also what makes `du` over-count clones (below), and they never include purgeable snapshot space.

When a size gates a decision ("how much will this free?"), or `df` barely moves after a delete, open [references/cow-clones.md](references/cow-clones.md) for the measured clone over-count, the per-package-manager table, and the `df`-delta recipe.

### Purgeable snapshot space (the thing `du` hides)

```bash
# List local snapshots holding purgeable space
tmutil listlocalsnapshots /

# Thin them (reclaims purgeable space invisible to du); needs sudo
sudo tmutil thinlocalsnapshots / 999999999999 4
```

## Step 1.5: Fast-path — the usual-suspects scan

Step 1 gives the honest *total*; this gives *where it went* without re-deriving the hunt by hand each time. `scripts/scan-suspects.sh` reads a public catalog of known reclaim targets (`scripts/suspects.tsv` — dev caches, build-artifact dirs, VM images), `du`s the ones that exist on this machine, and emits a ranked rollup with the **cleanup command and safety tier already attached**:

```bash
# Whole home (thorough; slower — du walks every tree)
bash "${CLAUDE_SKILL_DIR}/scripts/scan-suspects.sh" --home-dir "$HOME" --root "$HOME"

# Bound the build-artifact search to where projects live, raise the noise floor
bash "${CLAUDE_SKILL_DIR}/scripts/scan-suspects.sh" --root ~/repos --min-mb 1000
```

Output follows the structured `SUSPECT id=… tier=… size_kb=… cmd="…"` convention, plus a ranked human table and per-tier totals (`TIER_SAFE_KB=…`, `RECLAIMABLE_SAFE=…`). Work the tiers exactly as Step 4 — exhaust `safe` before `decision`, never blind-delete `userdata`.

⚠️ Those totals are `du` sums, so they are an **upper bound** wherever CoW clones apply, e.g. the `node_modules` / `.venv` suspects, which `uv` and `bun` clone from a global cache. Treat `RECLAIMABLE_*` as "at most this much"; confirm with a `df` delta. See [CoW clones](references/cow-clones.md).

**This augments Step 1, it does not replace it.** The scan only measures. The agent still reads `Avail` rather than `Capacity %`, checks snapshots when `du` and `df` disagree, and decides *which* `decision`/`userdata` items to remove.

`UNKNOWN size_kb=… path=…` lines are big directories the catalog does not name; inside a git repo that is usually a git-ignored build artifact ([repo-artifacts](references/repo-artifacts.md)). Adding a catalog row, the `CACHEDIR.TAG` rows and bounding a slow scan: [references/suspect-scan.md](references/suspect-scan.md). A scan of a whole near-full 1 TB home can take more than 10 minutes, so start it in the background or bound it with `--root` and `--min-mb`.

## Step 2: The OrbStack / Docker recovery play

OrbStack/Docker is frequently the dominant consumer (100+ GB seen). The VM image (`data.img.raw`) grows but **never shrinks on its own**. The recovery is: prune **inside** the VM, then OrbStack **auto-shrinks** the host image (unlike Docker Desktop, which needs manual reclaim).

```bash
# See what's reclaimable before pruning
docker system df

# Prune unused images + build cache (NOT volumes — see warning below)
docker system prune -a -f
```

**OrbStack Linux machines live in the same image.** When `data.img.raw` (its `du` size) is much larger than the `docker system df` total, list the machines: `orb list` prints each with its size. Removing one (`orb delete <name>`) destroys its filesystem, so it is a user decision.

### Never blind-prune named volumes

`docker volume ls -f dangling=true` lists named volumes (`olmap_postgres_data`, `docker_neo4j_data`, …) that are "unused" **only because no container is currently running** — they hold live project databases. `docker volume prune -a` wipes them. Without `-a`, Docker 23 and later remove only anonymous volumes; older versions remove the named ones too.

```bash
# Inspect first — named volumes are project data, anonymous-hash ones are scratch
docker volume ls -f dangling=true
```

Prune **only anonymous-hash volumes** (long hex names), never the human-named ones, and only after confirming with the user.

## Step 3: Third-party tooling

For a faster or interactive scan (`dust`, `dua`, `gdu`/`ncdu`) and their mise `aqua:` installs, open [references/third-party-tools.md](references/third-party-tools.md).

## Step 4: Tiered cleanup

Work top-down — exhaust the safe tier before touching anything that needs a decision.

| Tier | What | How | Notes |
|------|------|-----|-------|
| **Safe / regenerable** | Homebrew downloads | `brew cleanup -s` | Rebuilds on next install |
| | Go module cache | `go clean -modcache` | Re-downloads on next build |
| | pip cache | `pip cache purge` | |
| | uv cache | `uv cache clean` | **Blocks on the lock** while any `uvx`/`uv run` process (e.g. an MCP server) runs — find the holders with `pgrep -fl uvx` and `pgrep -fl 'uv (tool )?run'`, and read [troubleshooting](references/troubleshooting.md) before `--force` |
| | Downloaded toolchain archives and compile caches | catalog rows `espressif-dist`, `arduino-staging`, `arduino-cache` | Re-downloaded or rebuilt on next install or compile |
| | Playwright / Yarn / node-gyp caches | `rm -rf ~/Library/Caches/{ms-playwright,Yarn,node-gyp}` | Regenerable |
| **Needs a decision** | Docker images + build cache | `docker system prune -a -f` | OrbStack auto-shrinks host image after |
| | Old toolchains (asdf after a move to mise, superseded ESP-IDF tools and Python envs, Arduino cores) | catalog rows `asdf-installs`, `espressif-tools`, `espressif-python-env`, `arduino-packages` | Check nothing still uses a version first; recipes in [troubleshooting](references/troubleshooting.md) |
| | Local Time Machine snapshots | `sudo tmutil thinlocalsnapshots /` | Loses local restore points |
| **User data** | Named Docker volumes | confirm each | Live project databases — never blind-prune |
| | Anything in `~/Documents`, `~/Downloads` | user confirms | Irreplaceable |
| | Applications and Steam games | user picks | See [references/applications.md](references/applications.md): last-used dates are unreliable, and root-owned apps need `sudo` |

### Let the user pick

Once the targets are known, call `AskUserQuestion` with one `multiSelect` question per tier that has targets, instead of ending on a table and an open question. Each option names the target and its size, and describes the cleanup command and what is lost. Mark "(Recommended)" only in the `safe` tier. Option layout, splitting a large tier and the numbered-list fallback: [references/user-pick.md](references/user-pick.md).

- Run only the selected commands. Read `df` before and after **each**, and report that delta next to the scanned size.
- No answer means nothing runs. A ticked `userdata` item is the explicit yes for that item only.
- Snapshots and Docker images from the earlier steps are `decision` targets; a named Docker volume is `userdata`.

## Quick Reference

One-line commands per step (suspect scan, honest free space, container truth, snapshots, Docker reclaim, machine-readable `dust` sizes): [references/command-reference.md](references/command-reference.md).

## Error Handling

When a number does not reconcile or a cleanup command fails, open the symptom → cause → fix table in [references/troubleshooting.md](references/troubleshooting.md).

## Related Skills

- `launchservices-health` — when `launchservicesd` DB bloat (not disk usage) is the concern
- `macos-incident-postmortem` — when a freeze/panic, not a full disk, is the symptom
- `linux-plugin:linux-disk-usage` — the Linux complement to this APFS-specific skill
