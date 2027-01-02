---
created: 2026-07-07
modified: 2026-12-23
reviewed: 2026-12-23
name: comfy-registry-lifecycle
description: >-
  Comfy Registry release pipeline: release-please + lockfile drift traps, the empty-web/dist publish bug, version status states, phantom versions, icon/banner generation. Use when debugging a pack's publish pipeline.
allowed-tools: Bash(curl *), Bash(jq *), Bash(gh run list *), Bash(identify *), Bash(uvx --from cairosvg cairosvg *), Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/registry_banner_bg.py *), Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/registry_banner_compose.py *), Bash(uv lock *), Bash(bun install), Bash(bun run build *), Bash(git add *), Bash(unzip -l *), Read, Grep, Glob, Write, Edit
---

# comfy-registry-lifecycle

A ComfyUI custom-node pack's release flow: conventional commits →
release-please bumps `pyproject.toml` + `CHANGELOG.md` → merge the release
PR → the published GitHub release triggers `publish.yml` →
`Comfy-Org/publish-node-action` publishes to registry.comfy.org. The
failures below live in this flow (or the CI that gates it) and are easy to
ship without noticing, because the pipeline reports green while the
registry artifact is broken.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Setting up or debugging a pack's release-please -> publish.yml -> registry pipeline | Writing the pack's frontend/backend code itself -> `comfyui-node-authoring` |
| A published node's frontend or artwork isn't showing up correctly | Smoke-testing the pack in a running instance -> `comfyui-pack-live-smoke` |

## 1. `uv.lock` self-version drifts — release-please has no native uv.lock support

release-please bumps `pyproject.toml` but not the pack's own version in `uv.lock`. Before merging a release PR, or when scaffolding or auditing a pack, apply the `toml` `extra-files` updater and pre-release check in [references/uv-lock-and-changelog.md](references/uv-lock-and-changelog.md).

## 2. The registry "Updates" changelog — use native `COMFY_NODE_CHANGELOG`, not a post-publish PUT

Empty "Updates" section or a red post-publish changelog step (`tomllib`): export `COMFY_NODE_CHANGELOG` before publishing — step in [references/uv-lock-and-changelog.md](references/uv-lock-and-changelog.md).

## 3. Bumping a shared frontend-kit dependency: regenerate the lockfile *and* the built bundle together

Bumping a shared TS package a pack inlines at build time: regenerate `bun.lock` **and** rebuild `web/dist` in the same commit. CI symptoms and a pack-set consistency loop: [references/shared-kit-bump.md](references/shared-kit-bump.md).

## The empty-`web/dist` publish trap

For TS-built packs, the registry tarball is supposed to force-ship the
built frontend via `[tool.comfy] includes = ["web/dist"]`. The trap: a
published tarball can contain `web/dist/` as an **empty directory** — no
`index.js` — while `publish.yml` reports green.

Root cause is the publish action, not the include:

- `Comfy-Org/publish-node-action@v1` (and tags `1.0.0` / `1.0.1`) run an
  **unconditional `actions/checkout@v4`** that wipes a git-ignored
  `web/dist` a prior `bun run build` step produced. A pack that commits
  `web/dist` (the scaffold's layout) ships the committed copy instead, so there
  the same bug publishes a stale bundle rather than an empty one. **None of the tagged
  releases have a `skip_checkout` input.**
- `skip_checkout` exists **only on the action's `main` branch** (added
  2025-05-03, commit `c742414d`; no tagged release carries it).
- `comfy node publish` then packs git-tracked files + `includes`; its
  `zip_files` walks an included dir's contents **only if the dir exists at
  pack time** — if absent it writes an empty-dir entry. A wiped `web/dist`
  → empty `web/dist/` in the tarball.

**Fix** — pin the action to the commit that gates checkout on
`skip_checkout` (no tag has it yet):

```yaml
      - name: Publish Custom Node
        # @v1/1.0.x lack skip_checkout and wipe the built web/dist. Pin
        # the main commit that gates checkout on skip_checkout (no tag has it).
        uses: Comfy-Org/publish-node-action@d2366e7abb6ab16f3bb03e3520ae25c8cf749bc9  # v1.0.2-dev (main HEAD; skip_checkout not yet tagged)
        with:
          personal_access_token: ${{ secrets.REGISTRY_ACCESS_TOKEN }}
          skip_checkout: 'true'
```

`skip_checkout: 'true'` is **silently ignored** by `@v1` — passing it
without repinning does nothing, which is exactly what lets this hide for
weeks.

### Verify a publish actually shipped the frontend

Never trust a green `publish.yml` run — it succeeds even when the tarball
is empty. Download the real artifact and inspect it:

```sh
curl -s https://api.comfy.org/nodes/<node-id>/versions | jq -r '.[] | select(.version == "<version>") | .downloadUrl'
curl -sL "<downloadUrl>" -o /tmp/node.zip
unzip -l /tmp/node.zip 'web/dist/*'
```

No `index.js` in the listing ⇒ broken tarball.

## Version status: Pending vs Flagged vs Active

`api.comfy.org/nodes/<id>/versions` returns every version with a `status`:

| Status | Meaning | Action |
|---|---|---|
| `NodeVersionStatusPending` | the automated security scan has not finished. **Already installable**: `/install` serves it, though the listing does not show it yet | **auto-transitions** to Active, usually < a few hours — just wait |
| `NodeVersionStatusActive` | scan passed; installable | none |
| `NodeVersionStatusFlagged` | scan flagged it | **stuck** — does NOT auto-clear. Still installable. The listing (`/nodes/<id>` `latest_version`) shows it too: that field is the newest version that is neither Pending nor Banned. Full reasons: `GET /nodes/<id>/versions?include_status_reason=true` (undocumented public param — see the security-scan section below). Republishing re-runs the scan; appeal via Comfy-Org if a false positive |
| `NodeVersionStatusBanned` | moderation banned it | **not installable** — `/install` skips it and falls back to the newest non-banned version, which can be old and itself `deprecated` |
| `NodeVersionStatusDeleted` | removed from the registry | **presumed not installable** — installs are *expected* to fall back like Banned, but that is unverified: no Deleted version is publicly listed to test `/install` against (`GET /versions?statuses=NodeVersionStatusDeleted` returned 0 on 2026-10-12, vs 1,254 Banned). Publish a newer version to supersede it |

ComfyUI-Manager (and so `comfy node install`) resolves through
`GET /nodes/<id>/install`, which returns the newest **non-Banned** version —
Flagged and Pending included (a Deleted version is expected to be skipped too, not yet verified
against `/install`). Measured 2026-08-27 (laurigates/comfyui-image-browser#111):
a Flagged 0.1.32 resolved to 0.1.32, a Banned 0.1.30 resolved to 0.1.7.
Measured 2026-12-23: 12 of 12 nodes whose newest version was Pending resolved
to that Pending version, so a fix reaches installs before its scan ends.

Flag false-positives are real: an identical commit can flag one pack but
not a structurally-identical sibling. Don't assume your code is the
problem — get the scan reasons (email) first.

## The security scan: what flags, what the reasons mean, how to shrink the surface

Any finding flags a version, whatever its severity. When a version is `Flagged`, read [references/security-scan.md](references/security-scan.md) for reading the reasons, the known issue classes, shrinking the shipped surface, and the appeal path.

## Phantom versions (higher semver, ahead of git)

A version published once from a stale local copy can sit in the registry
**ahead of git** (e.g. `0.2.0` Active while git is at `0.1.7`). Because
install resolves to the highest-semver Active, Flagged or Pending version
(registry-backend `GetLatestNodeVersion`; a higher Deleted or Banned version is
listed by `/versions` but never installed, so it is not a phantom), that phantom becomes the
clean-install target and **outranks every later fix** below it. Two ways
out:

1. Release a version **> the phantom** (`Release-As`, below) — the fix must
   outrank it.
2. **Remove the phantom** from the registry dashboard — then the next
   Active version wins.

## `Release-As` can be lost in a squash-merge

To force release-please to a specific version (e.g. to leapfrog a
phantom), the commit that lands on the default branch needs a
`Release-As: X.Y.Z` **trailer**. What a squash-merge puts in that commit's body
depends on the repo setting:

```sh
gh api repos/<owner>/<repo> --jq .squash_merge_commit_message
```

| Value | Squash body | Where the trailer must be |
|---|---|---|
| `PR_BODY` | the PR description | a plain last line of the description |
| `COMMIT_MESSAGES` | the branch commit messages | a trailer in a branch commit; confirm it in the squash message box before merging |
| `BLANK` | nothing | squash cannot carry it |

A trailer inside backticks or mid-sentence is dropped in every case, and
release-please then falls back to a plain patch bump. **"Rebase and merge"**
keeps the commit message verbatim whatever the setting.

Do **not** hand-edit `.release-please-manifest.json` / `CHANGELOG.md` to
force a version — it conflicts with the automation.

## Standing feedback: the `registry-health` workflow

A `.github/workflows/registry-health.yml` (runs after publish, daily, and
on demand) that looks up the `pyproject.toml` version in the registry and
**fails + opens a `registry-health` issue** when that version is Flagged,
Banned, Deleted, stuck Pending, missing, or outranked by a phantom — auto-closing when
healthy — is the early-warning the publish pipeline lacks on its own.
A daily run whose verdict matches the issue's last alert posts nothing, and an
unchanged Flagged verdict ends with a warning instead of failing the run; the
`Comfy Registry / scan` commit status stays red either way.
On Flagged, Banned or Deleted it names the version `/install` actually resolves
to — the number that says whether anyone's install is broken (Flagged: no;
Banned: yes; Deleted: expected yes, not yet verified against `/install`). Only
Flagged and Banned carry scan findings (issue type / scanner / file /
description, from `?include_status_reason=true`), so the security-scan verdict
is readable without Discord; a Deleted body has no findings section, because
deletion is not a scan verdict. Worth adding to any new pack (the scaffold
emits it).

## Backport to the scaffold

If `publish.yml` is generated by a scaffold template (as it is for
`comfyui-node-scaffold` → `templates/comfyui-node-pack/`), fix the template in the same
sweep as any live packs, or every newly-scaffolded pack inherits the same
broken step.

## Icons & banners

Without `[tool.comfy] Icon`, the registry shows a generic placeholder. When creating or auditing pack art, follow [references/icons-and-banners.md](references/icons-and-banners.md): icon spec + `identify` framing gate, cairosvg (not ImageMagick), the banner pipeline (`scripts/registry_banner_*.py`), `Icon`/`Banner` URLs, and the release flow.

## Agentic Optimizations

| Context | Command |
|---|---|
| Read scan verdicts | `curl -s "https://api.comfy.org/nodes/<id>/versions?include_status_reason=true" \| jq -c '.[] \| select(.status == "NodeVersionStatusFlagged") \| {version, status_reason}'` |

## Verify

**#1/#2/lockfile issues**: static-checkable (YAML + actionlint; `uv lock`
diff is one line), but the changelog path is only exercised at real
publish time. Definitive proof = the **next release's publish job goes
green with a populated Updates section**.

**Shared-kit bump**: the pack-set consistency loop in
[references/shared-kit-bump.md](references/shared-kit-bump.md) shows
`range == locked` for every consumer.

**publish action pin**: the downloaded tarball lists a non-empty `web/dist/`.
