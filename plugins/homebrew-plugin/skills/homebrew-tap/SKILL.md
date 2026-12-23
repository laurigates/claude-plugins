---
created: 2026-12-04
modified: 2026-12-23
reviewed: 2026-12-23
name: homebrew-tap
description: "Homebrew tap repo: create and maintain homebrew-<name> with Formula/, README, CI. Use when starting a tap, auditing one, or writing its install steps."
user-invocable: false
allowed-tools: Bash(brew tap-new *), Bash(brew tap *), Bash(brew trust *), Bash(brew untrust), Bash(brew --repository *), Bash(brew audit *), Bash(brew style *), Bash(brew install *), Bash(brew test *), Bash(gh repo create *), Bash(gh repo view *), Bash(git remote get-url *), Read, Write, Edit, Grep, Glob, AskUserQuestion
---

# Homebrew Tap

A tap is a git repository of formulae (and optionally casks) that `brew` can
load. A personal or organization tap is the distribution route for software
that homebrew-core will not take, or will not take yet.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|------------------------|---------------------|
| Creating a `homebrew-<name>` tap repo | Writing or fixing one formula's Ruby: `homebrew-plugin:homebrew-formula-authoring` |
| Adding tap CI (`brew audit`, `brew test-bot`) | Pushing formula updates from a release workflow: `homebrew-plugin:homebrew-publish-from-ci` |
| Writing the tap's install instructions, including tap trust | Deciding whether homebrew-core would accept the project: `homebrew-plugin:homebrew-core-eligibility` |
| Auditing an existing tap's layout | Building the release binaries the formula points at: `rust-plugin:cargo-dist` |

## Take the owner and tap name from the project, or ask

Read the owner from the git remote (`git remote get-url origin`) and the tap
name from an existing `dist-workspace.toml` (`tap = "<owner>/homebrew-<name>"`)
or the README's install section. Ask with `AskUserQuestion` when neither
settles it. Most owners keep one tap named `homebrew-tap` for all their tools;
offer to save the answer as a user-level rule so later runs read it.

## Repository layout

GitHub taps are named `homebrew-<name>` so the short form `brew tap
<owner>/<name>` resolves. Formulae go in `Formula/`, casks in `Casks/`,
external commands in `cmd/`. `brew` reads the first of `Formula/`,
`HomebrewFormula/` or the repository root that exists and ignores the others,
so use `Formula/` and keep the root for the README and CI.

```
homebrew-tap/
├── Formula/
│   └── <name>.rb
├── .github/workflows/
│   ├── tests.yml        # brew test-bot on pull requests
│   ├── publish.yml      # brew pr-pull, when the tap ships bottles
│   └── autobump.yml     # scheduled version bumps
└── README.md
```

Create it with the generator, which also writes the CI workflows, then push:

```bash
brew tap-new <owner>/homebrew-tap
gh repo create <owner>/homebrew-tap --public --push --source "$(brew --repository <owner>/homebrew-tap)"
```

A tap must be public for users to install from it without credentials. A
formula named like a homebrew-core formula cannot be installed beside it, so
pick a distinct name when the core name is taken.

## Install instructions: tap trust

Since Homebrew 6.0.0 a non-official tap must be trusted before `brew` loads
code from it. An untrusted tap fails with a refusal to load the formula. The
README should give the form that works on current Homebrew:

| Install form | Trust it grants |
|--------------|-----------------|
| `brew install <owner>/tap/<formula>` | Only that formula; the tap is added automatically. Recommended |
| `brew tap <owner>/tap` then `brew trust --formula <owner>/tap/<formula>` then `brew install <formula>` | One formula, short name afterwards |
| `brew tap <owner>/tap` then `brew trust <owner>/tap` | Every current and future formula, cask and command in the tap |

Recommend per-formula trust to users; whole-tap trust suits the tap's own
maintainer. `brew trust` with no argument lists trusted entries, `brew untrust`
lists untrusted ones. Trust follows the canonical name, so a renamed formula
needs trusting again. The `HOMEBREW_NO_REQUIRE_TAP_TRUST` variable is
deprecated; do not document it as a workaround.

README skeleton:

````markdown
# <owner>/homebrew-tap

```bash
brew install <owner>/tap/<formula>
```

| Formula | Description |
|---------|-------------|
| `<formula>` | <one line> |
````

## CI

`brew tap-new` writes a `tests.yml` that runs `brew test-bot` on every pull
request: it audits, builds, runs each formula's `test do` block and, with the
publish workflow, uploads bottles. Keep it. For a tap whose formulae install
prebuilt release binaries (the usual case for a cargo-dist project) bottles add
nothing, and a lighter job is enough:

```yaml
jobs:
  audit:
    runs-on: macos-latest
    steps:
      - uses: Homebrew/actions/setup-homebrew@main
      - run: brew audit --strict --online <owner>/tap/<formula>
      - run: brew install <owner>/tap/<formula>
      - run: brew test <owner>/tap/<formula>
```

`Homebrew/actions` has dated tags (`2026.12.16.1`). Its README and `brew tap-new`
both pin a commit SHA with the tag in a comment; do the same if the repo pins
actions. Add an
`ubuntu-latest` leg when the formula supports Linux.

Before pushing a formula change, trust the tap on your own machine once
(`brew trust <owner>/tap`; a tap you made with `tap-new` is not trusted either),
then:

| Check | Command |
|-------|---------|
| Style and policy | `brew audit --strict --online <owner>/tap/<formula>` |
| Ruby style only | `brew style <owner>/tap` |
| Install from source | `brew install --build-from-source <owner>/tap/<formula>` |
| Run the test block | `brew test <owner>/tap/<formula>` |

## Maintenance

- Users get updates through `brew update` and `brew upgrade`; nothing on the
  tap side triggers it.
- When a user reports a stale tap, `brew untap` then `brew tap` forces a fresh
  clone.
- Keep the README formula table in step with `Formula/`.
- When the project becomes eligible for homebrew-core and is accepted there,
  remove the tap formula or point the README at core: Homebrew will not steer
  core users back to an upstream tap.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Where the tap lives locally | `brew --repository <owner>/tap` |
| Audit one formula, CI-strict | `brew audit --strict --online <owner>/tap/<formula>` |
| List trusted taps and items | `brew trust` |
| Confirm the remote tap exists | `gh repo view <owner>/homebrew-tap --json visibility` |
