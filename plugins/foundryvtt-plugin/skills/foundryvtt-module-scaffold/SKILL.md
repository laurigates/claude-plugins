---
created: 2026-06-26
modified: 2027-01-02
reviewed: 2027-01-02
name: foundryvtt-module-scaffold
description: >-
  Local files only: a new FoundryVTT v13 module tree (Vite + TS + bun + biome,
  CI, release-please), basic/app/libwrapper variants; no GitHub repo. Use when
  generating a new module's files.
allowed-tools: Bash(cargo-generate generate *), Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/verify-module.py *), Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/check-fleet-drift.py *), Bash(git init -b main), Bash(bun install), Bash(bun add -d fvtt-types), Bash(npm view fvtt-types *), Bash(just check *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-template-smoke.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-manifest-invariants.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-app-biome-format.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-fleet-drift.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-biome-markdown-off.sh *), Read, Write, Edit, Grep, Glob, TodoWrite
args: "[repo-name] [title] [description] [basic|app|libwrapper]"
argument-hint: foundryvtt-x "<title>" "<description>" [basic|app|libwrapper]
---

# foundryvtt-module-scaffold

Bootstrap a new FoundryVTT v13 **module** repo built with **Vite + TypeScript +
bun + biome**, leaving only the actual module logic to implement. The generated
repo passes `just check` (typecheck + build + lint + test) from the first commit
and distributes via the GitHub-release manifest-URL convention.

## When to Use This Skill

| Use this skill when... | Use the alternative when... |
|---|---|
| Starting a new FoundryVTT module repo — CI-green TS toolchain, release-please, and a basic/app/libwrapper skeleton before writing module logic | You want the full pipeline (repo created + seeded + gitops-adopted) → `foundryvtt-module` |
| Spinning up a FoundryVTT module backlog idea | Adding a feature to an *existing* module — this creates a **new** repo |

## The architecture it scaffolds

**TypeScript source in `src/` (entry `src/module.ts`), built to `dist/<id>.mjs`
via Vite library mode.** `vite-plugin-static-copy` places `module.json`, `lang/`,
`styles/` (and `templates/` for the app variant) into `dist/`, which Foundry
serves as the module root. `tsc --noEmit` type-checks; Vite emits — decoupled.

- **Type gate**: `bun run typecheck` → `tsc --noEmit`. Foundry globals are typed
  by loose local ambient shims (`src/foundry-shims.d.ts`), so the build is
  self-contained and CI-green without the (beta) `fvtt-types`. Verify
  the real Foundry API before relying on a shape — the shims are deliberately
  loose. Opt into `fvtt-types` later if you want richer types.
- **Build**: `bun run build` → `vite build` → `dist/<id>.mjs` + copied assets.
- **Dev**: `bun run dev` → Vite dev server on `:30001` proxying everything to
  Foundry on `:30000` except `/modules/<id>/`, which it serves from source and
  reloads on change. Foundry must already list the module (symlink `dist/`).
- **Distribute via GitHub release**: `module.json` `manifest` →
  `releases/latest/download/module.json`, `download` →
  `releases/latest/download/<id>.zip`. release-please bumps `$.version` in both
  `package.json` and `module.json`; the release job builds, zips `dist/`, and
  attaches the assets. No foundryvtt.com submission is needed to install by URL
  (only to be *listed* in the in-app package browser).

## Three variants

| Variant | Use when | Adds on top of basic |
|---------|----------|----------------------|
| `basic` (default) | Settings + lifecycle behavior — the minimal well-formed module. | `init`/`ready` hooks, a registered `world` setting, i18n, scoped CSS. |
| `app` | The module has a UI panel. | An `ApplicationV2`/`HandlebarsApplicationMixin` window (`src/app.ts` + `templates/app.hbs`) and a `game.settings.registerMenu` button that opens it. |
| `libwrapper` | The module patches a core/system method. | `src/patches.ts` with a `libWrapper.register(...)` call **and** a manual monkey-patch fallback when lib-wrapper is absent; a `relationships.recommends` entry for `lib-wrapper`. |

**Decision rule:** `basic` for behavior driven by hooks/settings; `app` when the
module surfaces a window or dialog; `libwrapper` when it overrides a core method
(the conflict-safe way to do that on Foundry). Variants compose conceptually —
start from the closest one and add the rest by hand.

## How to run

The module is generated from a [cargo-generate](https://cargo-generate.github.io/cargo-generate/)
template, [`templates/foundryvtt-module/`](../../templates/README.md). It needs
`cargo-generate`, a Homebrew formula and a crate. When it is missing, ask the
user to install it.

Run it from the directory where the module should land (the one holding the
user's other module clones), or add `--destination <parent-dir>`. Take `<owner>`
(the GitHub account) and `<author>` from context: the git remote, a sibling
module's `module.json`, or `gh api user`. They end up in `module.json`'s
`url`/`manifest`/`download` and `authors`, and in `LICENSE`.

```sh
cargo-generate generate --path ${CLAUDE_SKILL_DIR}/../../templates/foundryvtt-module --name foundryvtt-initiative-tweaks --vcs none --silent --define "display_name=Initiative Tweaks" --define "description=Small quality-of-life tweaks to the combat initiative tracker." --define variant=basic --define "github_owner=<owner>" --define "author_name=<author>"
```

| Value | Meaning |
|-------|---------|
| `--name` | The GitHub repo, `foundryvtt-<kebab>`. The Foundry module id is this name without the leading `foundryvtt-`. |
| `display_name`, `description` | `module.json` `title` and `description` |
| `variant` | `basic`, `app` or `libwrapper` |
| `github_owner`, `author_name` | Required; there is no default |
| `fvtt_min`, `fvtt_verified` | Optional `module.json` compatibility, default `12` and `13` |

Foundry v14 is the current stable release. The templates were written for v13,
so add `--define fvtt_verified=14` only once the module has been tested on v14.

What to know when it fails or surprises:

- **Keep `--silent`.** Without it every missing value, optional ones included,
  is prompted for, and with no terminal that fails with `not a terminal`. With it, a missing
  required value is an error that names the value.
- **A value may not contain a double quote or a backslash.** The run is refused.
- **A refused run leaves an empty directory**, and the next run then stops with
  `Target directory ... already exists`. Remove the empty directory first. An
  existing module is never overwritten.
- **A misspelled `--define` name is ignored without a message**, so an optional
  value silently keeps its default.
- **A repo name that is not kebab-case is changed**, not refused:
  `foundryvtt-Bad_Id` becomes `foundryvtt-bad-id`.

### Verifying a module

```sh
python3 ${CLAUDE_SKILL_DIR}/scripts/verify-module.py foundryvtt-initiative-tweaks
```

Audits an **existing** module and emits a
machine verdict (`MODULE_ID_MATCH=`, `ESMODULES=`, `MANIFEST_URL=`,
`DOWNLOAD_URL=`, `RELEASE_ZIP=`, `DECLARED_ASSETS=`, `LOCKFILE=`, then
`ISSUE_COUNT=` and `STATUS=`). Exit 1 on ERROR.

| `STATUS=` | Meaning |
|-----------|---------|
| `ERROR` | Foundry cannot install, load, or update the published module — the id disagrees across `module.json` / `vite.config.ts` / `src/constants.ts`, `esmodules` names a file the build never emits, or an install URL resolves to a release asset nobody uploads. |
| `WARN` | It loads, but something is unfinished (a declared asset that 404s, no `bun.lock` yet). A fresh scaffold is `WARN` until `bun install` runs. |
| `OK` | Nothing outstanding. |

The generated repo asserts the same invariants in `tests/manifest.test.ts`, which
its own `test` CI job runs on every PR — so a rename that drifts one of the five
places the module id appears fails a PR, not a user's install.

### Fleet drift

`python3 ${CLAUDE_SKILL_DIR}/scripts/check-fleet-drift.py --fleet-root <dir>`
reports (never fixes) template-vs-module drift; see
[references/fleet-drift.md](references/fleet-drift.md).

## What you get

A repo where `just check` passes from the first commit; the full file list per variant is in [references/generated-repo.md](references/generated-repo.md#what-you-get).

## After scaffolding

In order:

```sh
cd foundryvtt-<name>
git init -b main
bun install
just check
```

Seed `main` directly (the repo is unprotected until gitops adopts it) — pushing
a feature branch first would leave `main` missing on origin and force a rename +
default-branch fixup later. `bun install` writes `bun.lock`, which the seed
commit must include (CI uses `--frozen-lockfile`).

Then implement, and wire up infra:

1. **Implement the module** — for `basic`, `src/module.ts` + `src/settings.ts`;
   for `app`, `src/app.ts` + `templates/app.hbs`; for `libwrapper`, replace the
   `Token._draw` example in `src/patches.ts` with the real target.
2. **Add the repo to `gitops/repositories.tf`** with `release_please = true` and
   a `foundryvtt` topic (mirror the `foundryvtt-mcp` entry). On apply, gitops
   pushes the release-please App credentials.

**Or skip steps entirely:** run the **`/foundryvtt-module`** orchestrator, which
chains scaffold → `gh repo create` → seed `main` → the gitops PR.

## Hard rules baked into the output

- **`id` is the single source of truth.** `module.json` `id`, the install
  folder, and the release zip name all derive from the repo name. Lowercase
  kebab-case only.
- **ESM-only, paths byte-match the manifest.** `esmodules` references
  `<id>.mjs`; the Vite output filename is pinned to match. A mismatch is a silent
  load failure — `tests/manifest.test.ts` fails the PR that introduces it.
- **Target the harness-pinned Foundry version.** Keep `module.json`
  `compatibility.{minimum,verified}` in sync with what you test against. Verify
  the Foundry API against <https://foundryvtt.com/api/> or the live console — not
  memory.
- **Do not commit `dist/`.** It is git-ignored and rebuilt; CI builds it for
  releases.
- **Scoped CSS.** Every selector is prefixed with the module id — keep it that
  way so styles never clobber core or other modules.
- **Never hand-edit `CHANGELOG.md` or the `version` fields** — release-please
  owns them (it bumps both `package.json` and `module.json`).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Scaffold a module | The command in [How to run](#how-to-run) |
| Verify a generated module | `cd foundryvtt-X && bun install && just check` |
| Gate the finishing pass (machine verdict) | `python3 ${CLAUDE_SKILL_DIR}/scripts/verify-module.py foundryvtt-X` |
| Test the template and the printed command | `bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-template-smoke.sh` |
| Prove the finishing-pass gate still fires | `bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-manifest-invariants.sh` |
| Prove the app variant passes biome at any module-id length | `bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-app-biome-format.sh` |
| Test the fleet-drift checker | `bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-fleet-drift.sh` |
| Prove every variant keeps biome off its Markdown | `bash ${CLAUDE_SKILL_DIR}/scripts/tests/test-biome-markdown-off.sh` |

## Notes & deferrals

Biome pin single-sourcing, Renovate, `fvtt-types`, and the tests not scaffolded (Quench, Playwright): [references/generated-repo.md](references/generated-repo.md#notes--deferrals).

