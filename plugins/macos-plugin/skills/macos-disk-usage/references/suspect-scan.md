# Suspect Scan: Reading and Extending It

Detail for Step 1.5 of [SKILL.md](../SKILL.md), `scripts/scan-suspects.sh`.

## `CACHEDIR.TAG` rows

Besides the catalog, the scan reports any directory holding a `CACHEDIR.TAG` with the [spec signature](https://bford.info/cachedir/) as `id=cachedir-tag`: cargo `target/` folders kept outside a repo, and other build-tool caches no catalog row names. It is `tier=safe`, except a tagged folder that is the home folder or a scan root, or sits directly under one, which is `tier=decision`: its removal would take a whole top-level tree.

## `UNKNOWN` lines

Any big directory *not* in the catalog is surfaced as `UNKNOWN size_kb=… path=…`. When one recurs, add it to `suspects.tsv` **as a pattern** (never a machine-specific path — this repo is public) and open a PR; the catalog grows from real findings. Catalog columns and placeholders (`{dir}`, `{parent}`) are documented in the file's header. An `UNKNOWN` inside a git repo is usually a git-ignored build artifact; size and trace it with [repo-artifacts.md](repo-artifacts.md).

## Running it

- **Runtime scales with disk size** — `du` walks every tree; `--root "$HOME"` on a near-full 1 TB disk ran for more than 10 minutes. Start it in the background and show a quick `du -skx` of the top-level folders meanwhile, or bound it with `--root <project-dir>` and `--min-mb`, or use `dust` (Step 3) for a parallel walk.
- **The catalog is the shared artifact; the scan *output* is machine-specific** — keep it in scratch, never commit it.

## What the OrbStack play reclaimed

A real session reclaimed **85 GB** this way (159 images / 57 GB reclaimable, 42 GB build cache), after which OrbStack auto-shrank the host image **103 GB → 33 GB**.

In another session a 23 GB Ubuntu machine accounted for the whole gap between
`data.img.raw` and the `docker system df` total.
