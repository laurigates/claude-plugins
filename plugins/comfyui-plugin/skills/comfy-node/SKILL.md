---
created: 2026-06-04
modified: 2027-01-02
reviewed: 2027-01-02
model: opus
name: comfy-node
description: >-
  New ComfyUI node pack to a gitops-adopted repo: scaffold, create + seed the
  GitHub repo, open the gitops adoption PR. Use when standing up a new comfyui
  node pack end to end.
allowed-tools: Bash(cargo-generate generate *), Bash(python3 ${CLAUDE_SKILL_DIR}/../comfyui-node-scaffold/scripts/verify-pack.py *), Bash(gh repo view *), Bash(gh repo create *), Bash(git init -b main), Bash(git config user.name), Bash(git add *), Bash(git commit *), Bash(gh auth status), Bash(test *), Bash(grep *), Bash(uv sync *), Bash(bun install), Bash(just check *), Bash(just assets *), Bash(gh pr create *), Bash(gh label list *), Bash(gh secret list *), Bash(gh api *), Bash(task project:comfyui-nodes export), Bash(jq *), Read, Write, Edit, Grep, Glob, TodoWrite, AskUserQuestion
---

<!-- skill-size-exception: scripts/plugin-compliance-check.sh check_skill_body (comfy-node gitops-owner block, #2142) -->

# comfy-node

Take a ComfyUI custom-node **idea** and drive it through every step from empty
to publish-ready, collapsing the manual repo-creation + gitops wiring into one
orchestrated pass with a single human approval gate.

This is the orchestrator around the `comfyui-node-scaffold` skill (which only
generates the local repo). Use `comfyui-node-scaffold` alone if you just want
the files; use **this** when you want the GitHub repo created, pushed, and
adopted into gitops too.

> **Canonical owner of the gitops adoption procedure.** Phases 3–5 below
> (seed `main` → open the gitops PR → human gate → remove the import block),
> the branch-protection hook note, and the generic failure-mode rows are the
> single source of truth for **every** repo class, not just ComfyUI
> packs. `foundryvtt-plugin:foundryvtt-module` carries only its own deltas and
> defers here. If you arrived from another skill, read
> [Adapting Phases 3–5 to another repo class](#adapting-phases-35-to-another-repo-class)
> first — it names every value you substitute.

## When to Use This Skill

| Use this skill when... | Use the alternative when... |
|---|---|
| The user gives an idea and wants the whole pipeline stood up — repo created, seeded, and gitops-adopted | You only want the local files → `comfyui-node-scaffold` |
| Spinning up a `project:comfyui-nodes` taskwarrior backlog idea end to end | Adding a node to an *existing* pack → edit that repo directly |

Do **not** use it to add a node to an existing pack, or to publish a release
(release-please + `publish.yml` already automate that once the repo exists).

## The shape it automates

idea → `cargo-generate` template → `gh repo create` + seed `main` → gitops PR → **human merges the gitops PR** → tofu-apply on release → remove the import block → implement + release. There is no scaffold PR, and the gate is never merged on the user's behalf. Diagram: [references/pipeline-overview.md](references/pipeline-overview.md).

## Preconditions

- Run from the directory that holds your pack clones (the new repo lands as a
  sibling of your other packs, which `verify-pack.py` compares it with).
- `cargo-generate` is installed (a Homebrew formula and a crate); ask the user to
  install it when it is missing.
- `gh auth status` is a **personal** account that can create repos. The gitops
  GitHub App *cannot* create repos on user accounts — that is exactly why the
  repo is created out-of-band here and then imported into Terraform state.
- `<iac-dir>` is clean (no uncommitted `repositories.tf` / `main.tf`
  changes) so the orchestrator's gitops PR is isolated.

## Values from context

The commands in Phases 1–5 use four placeholders. Resolve them before Phase 1;
none of them has a default.

| Placeholder | Meaning | Where it comes from |
|---|---|---|
| `<owner>` | GitHub account that owns the pack repos; also the scaffold's `publisher` | `PublisherId` in a sibling pack's `pyproject.toml`, else `gh api user --jq .login` |
| `<author>` | Name in the generated LICENSE and `pyproject.toml` authors; the scaffold's `author_name` | `authors[0].name` in a sibling pack's `pyproject.toml`, else `git config user.name` |
| `<iac-repo>` | `owner/name` of the repo that manages repository settings as code | `iac_repo:` in `.claude/comfyui-plugin.local.md` |
| `<iac-dir>` | Local clone of `<iac-repo>` | `iac_dir:` in the same file |

When the settings file has no `iac_repo:`, ask once how this user's repo
settings and secrets are managed: infrastructure as code, organization
secrets, or by hand. Offer to save the answer to `.claude/comfyui-plugin.local.md`
so later runs skip the question. Phases 4–5 assume a Terraform/OpenTofu repo
with a `repositories.tf` map and `import` blocks; for any other answer, set
the secrets and branch protection the way the user named, and skip the
`<iac-repo>` steps.

## Phase 0 — Derive and confirm the spec

From the idea, derive and **show the user** before creating anything external:

| Field | How to derive | Example |
|-------|---------------|---------|
| `--name` | `comfyui-<kebab>`; reuse the family prefix (`touch-…` for touch UX). | `comfyui-touch-resize` |
| `display_name` | Title-case. | `Touch Resize` |
| `description` | One line, registry-facing. | `Selection-gated corner grab-handle resize for ComfyUI nodes and groups on touch.` |
| `variant` | `gesture` for canvas interactions (resize/move/region); `frontend` for a per-widget modal; `backend` only if it reads disk / serves data. | `gesture` |
| `widgets` | CSV of target widget names (modal variants only; omit for `gesture`). | — |
| topics | `["comfyui","comfyui-nodes",…]` + facet tags. | `…,"mobile","touch","resize"` |

Confirm the name and variant with the user — these are hard to change after the
repo exists. If the idea matches a `project:comfyui-nodes` task, mark it
in_progress:

```sh
task project:comfyui-nodes export | jq -r '.[] | select(.description | test("resize"; "i")) | .uuid'
```

## Phase 1 — Preflight (fail fast if the name is taken)

```sh
test ! -e comfyui-touch-resize && echo "local: free" || echo "local: EXISTS"
```

```sh
grep -q '"comfyui-touch-resize"' <iac-dir>/repositories.tf && echo "gitops: EXISTS" || echo "gitops: free"
```

```sh
gh repo view <owner>/comfyui-touch-resize >/dev/null 2>&1 && echo "github: EXISTS" || echo "github: free"
```

All three must report free. Stop and surface any collision.

## Phase 2 — Scaffold + local green check

```sh
cargo-generate generate --path ${CLAUDE_SKILL_DIR}/../../templates/comfyui-node-pack --name comfyui-touch-resize --vcs none --silent --define "display_name=Touch Resize" --define "description=Selection-gated corner grab-handle resize for ComfyUI nodes and groups on touch." --define variant=gesture --define "publisher=<owner>" --define "author_name=<author>"
```

What a refused run leaves behind, and the optional values, are in
`comfyui-node-scaffold` § How to run. Then install and check it locally:

```sh
cd comfyui-touch-resize
```

```sh
uv sync --group dev
```

```sh
bun install
```

```sh
just check
```

On a fresh pack exactly one test may fail: `test_registry_display_assets_present`,
the artwork gate. Fix any other failure locally before creating the remote repo.
Clear the artwork gate now if you can: replace the placeholder glyph in `icon.svg`
and `banner.svg`, delete the `PLACEHOLDER-GLYPH` markers, run `just assets`,
`git add` the PNGs and re-run `just check` until it passes. Otherwise CI on `main`
stays red until Phase 6 does it, so tell the user.

The pack ships the registry icon/banner SVGs + `Icon`/`Banner` wiring and the
renovate / registry-health / clear-autorelease workflows. The **finishing-pass
audit** (issue #1877), run in Phase 6, grades what the template cannot do itself. Before the first release, run `just assets` (rasterizes `icon.svg` /
`banner.svg` → the PNGs the registry serves; needs `rsvg-convert`) and commit the
PNGs. The screenshot pipeline stays deferred to the `comfyui-screenshot-pipeline`
skill (`just screenshots`) — surface it as a Phase 6 follow-up.

Treat the audit's ERROR rows as blocking, not as notes: `Icon`/`Banner` already
point at PNG URLs, so a pack that skips `just assets` publishes a 404 icon. The
pack's own `tests/test_publish_hygiene.py` fails CI on exactly that, and Phase 6
re-checks it before hand-back.

## Phase 3 — Create the GitHub repo and seed `main`

Seed `main` **directly** as the first commit — no scaffold branch, no PR. The
repo has no branch protection yet (gitops adds it on adoption in Phase 5), so
this is allowed, and it avoids the branch juggling you'd otherwise hit: if the
first push were a feature branch, `main` would be missing on origin, forcing a
later rename + default-branch change + base-branch fixups. Pushing `main` first
sidesteps all of it. Implementation work afterward goes through feature-branch
PRs as normal (protection is live by then).

```sh
git init -b main
```

```sh
git add -A
```

```sh
git commit -m "feat: scaffold comfyui-touch-resize (gesture pack)"
```

```sh
gh repo create <owner>/comfyui-touch-resize --public --source . --remote origin --push
```

> **Branch-protection hook note (expect this):** in a Claude Code session the
> `branch-protection` hook **will** block the agent from `git add`/`commit` on
> `main` (confirmed on the first real run). For a brand-new, not-yet-protected
> repo this is a false positive. Hand the whole seed to the user as one
> paste-safe line to run with the `! ` prefix, e.g.:
>
> ```
> cd <repo> && git add -A && git commit -m "feat: scaffold <name> (gesture pack)" && gh repo create <owner>/<name> --public --source . --remote origin --push
> ```
>
> (`git add -A` is fine in the *user's* shell — the hook that blocks it is
> agent-side.) Do **not** work around it by seeding a feature branch — that
> reintroduces the missing-`main`/rename juggling this phase exists to avoid.
> Don't fight the hook with quoting tricks either.

The `--push` makes the seeded `main` the default branch.

## Phase 4 — Open the gitops PR (entry + transient import block)

Two edits in `<iac-dir>`, on a dedicated branch.

**`<iac-dir>/repositories.tf`** — add to the active repositories `locals` block,
next to the other `comfyui-*` entries (mirror `comfyui-touch-connect`):

```hcl
    "comfyui-touch-resize" = {
      description    = "Selection-gated corner grab-handle resize for ComfyUI nodes and groups on touch"
      visibility     = "public"
      release_please = true
      comfy_registry = true
      topics         = ["comfyui", "comfyui-nodes", "mobile", "touch", "resize"]
    }
```

**`<iac-dir>/main.tf`** — add a transient `import` block alongside the existing
ones at the top of the file:

```hcl
import {
  to = github_repository.this["comfyui-touch-resize"]
  id = "comfyui-touch-resize"
}
```

Validate, branch, commit, push, open the PR (run inside `<iac-dir>`):

```sh
just check
```

```sh
git -C <iac-dir> switch -c feat/adopt-comfyui-touch-resize
```

```sh
git -C <iac-dir> add repositories.tf main.tf
```

```sh
git -C <iac-dir> commit -m "feat: adopt comfyui-touch-resize (comfy_registry)"
```

```sh
git -C <iac-dir> push -u origin feat/adopt-comfyui-touch-resize
```

```sh
gh pr create -R <iac-repo> -a @me -l chore -l opentofu --title "feat: adopt comfyui-touch-resize (comfy_registry)" --body-file /tmp/gitops-pr-body.md
```

Write a short body (to `/tmp/gitops-pr-body.md`) rather than `--fill` — it's an
infra PR that triggers an apply, so spell out what merge does: imports the repo,
pushes `REGISTRY_ACCESS_TOKEN` + release-please credentials, applies the
branch-protection ruleset, and that a follow-up PR removes the import block. Use
labels `chore` + `opentofu` (check they exist with
`gh label list -R <iac-repo>`).

Set metadata per `github-metadata-hygiene` (assignee `@me`, the running user;
skip self-reviewer, since the author is the running user). The `tofu-plan.yml` workflow
posts the plan as a comment on the PR; the expected plan **imports** the repo
and **creates** the
`REGISTRY_ACCESS_TOKEN` secret + release-please var/secret + branch-protection
ruleset.

## Phase 5 — Human gate, then finish

Hand the user the new repo URL and the **gitops PR** URL. **The user merges the
gitops PR** — that starts the apply chain on shared infra state (release-please
cuts a gitops release PR; merging that publishes a release, which triggers
`tofu-apply.yml`). Do not merge it for them.

After the user confirms the tofu apply landed, verify the wiring and remove the
now-dead import block:

```sh
gh secret list -R <owner>/comfyui-touch-resize
```

```sh
gh api repos/<owner>/comfyui-touch-resize/actions/variables/RELEASE_PLEASE_CLIENT_ID --jq .name
```

`REGISTRY_ACCESS_TOKEN` should be listed; the variable lookup should return its
name. Then open the import-block-removal follow-up PR (it is a one-time
adoption artifact — leaving it is harmless but untidy):

```sh
git -C <iac-dir> switch -c chore/remove-comfyui-touch-resize-import
```

Remove the `import { … "comfyui-touch-resize" … }` block from `main.tf`, then:

```sh
git -C <iac-dir> commit -am "chore: remove one-time import block for comfyui-touch-resize"
```

```sh
git -C <iac-dir> push -u origin chore/remove-comfyui-touch-resize-import
```

```sh
gh pr create -R <iac-repo> -a @me -l chore --fill --title "chore: remove comfyui-touch-resize import block"
```

## Adapting Phases 3–5 to another repo class

Phases 3–5 are repo-class-agnostic: the seed-`main`-first rationale, the
branch-protection hook workaround, the `import`-block mechanics, the human gate,
and the import-block-removal follow-up are identical for a ComfyUI pack, a
FoundryVTT module, or anything else gitops adopts. Only these values change —
substitute them and the phases read verbatim:

| Substitute | ComfyUI pack (the examples above) | How to find yours |
|---|---|---|
| Repo name | `comfyui-touch-resize` | The caller skill's Phase 0 spec |
| `<iac-dir>` | A sibling clone of the pack directory | The clone's path relative to where you run, e.g. `../<name>` from a nested workspace |
| `repositories.tf` adoption flags | `release_please = true` + `comfy_registry = true` | `release_please = true` is universal; extra flags are per-repo-class |
| Seed commit subject | `feat: scaffold <name> (gesture pack)` | `feat: scaffold <name> (<variant> <noun>)` |
| Phase 5 verification | `gh secret list` (`REGISTRY_ACCESS_TOKEN`) **and** the `RELEASE_PLEASE_CLIENT_ID` variable lookup | Check one probe per flag you set; `release_please` always means the `RELEASE_PLEASE_CLIENT_ID` variable |

Everything else — the commands, the PR-body guidance, the labels, the metadata
hygiene, the failure-mode rows below — applies unchanged.

## Phase 6 — Verify the finishing pass, then hand back

**Run the gate before declaring done** — do not close on a self-authored summary:

```sh
python3 ${CLAUDE_SKILL_DIR}/../comfyui-node-scaffold/scripts/verify-pack.py comfyui-touch-resize
```

Read `STATUS=`; the exit code is 1 on ERROR.

| `STATUS=` | Action |
|-----------|--------|
| `ERROR` | **Not done.** Finish it now — the ERROR rows are publish-blocking (missing `icon.png`/`banner.png`, or surviving `PLACEHOLDER-GLYPH`). `just assets`, commit the PNGs, re-run. |
| `WARN` | Deferrable. Log each WARN to `project:comfyui-nodes` in taskwarrior (the queue that outlives this session) and say so in the hand-back. |
| `OK` | Hand back. |

An ERROR is never a follow-up item. It shipped that way three times —
`comfyui-touch-manager` (`Icon = ""`, weeks), `comfyui-output-swap` (31 hours),
`comfyui-touch-shim` — each recorded in the closing report as "tracked, not
blocking" and each caught only when the user noticed.

The pipeline is now live: conventional-commit feature PRs → merge → release-please
PR → merge → tag → `publish.yml` publishes to registry.comfy.org. Tell the user
what's left:

- Implement the pack logic (for `gesture`: tune `src/index.ts` — groups
  support, affordance hint, the anisotropic-scale TODO).
- First merged `feat:`/`fix:` commits drive the first release-please PR.

Log durable follow-ups (groups support, browser smoke matrix, the jsdom modal
DOM test gap) to `project:comfyui-nodes` per `taskwarrior-cross-session`.

## Failure modes & guards

When a phase fails — `publish.yml` `--token` error, empty release-please `client-id`, `403` on repo create, a tofu plan showing *create* instead of *import*, red `just check` in gitops — look up the symptom in [references/failure-modes.md](references/failure-modes.md).

## Notes

- The orchestrator never runs `tofu apply` — all applies go through the gitops
  repo's apply workflow (here, `tofu-apply.yml` triggered by publishing the
  release-please release; see `<iac-dir>/CLAUDE.md` or its README). Local
  `<iac-dir>` work is `plan`/`validate` only.
- The template ships the registry finishing-pass pieces (icon/banner SVGs +
  wiring, renovate + registry-health + clear-autorelease workflows) and
  `verify-pack.py` audits the rest; `just assets` (rsvg-convert) produces the served PNGs. See the
  finishing-pass note in Phase 2 (issue #1877).
- Screenshots pipeline + `docs/blueprint/` PRD/ADR set are not scaffolded; add
  them later from a reference pack (the `comfyui-screenshot-pipeline` skill) if
  the pack warrants them.
