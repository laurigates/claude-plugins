---
created: 2025-12-16
modified: 2026-12-22
reviewed: 2026-12-22
name: biome-tooling
description: "Biome all-in-one JS/TS formatter, linter and import sorter. Use when setting up formatting/linting, moving a Biome 1.x config to 2.x, or migrating from ESLint+Prettier."
user-invocable: false
allowed-tools: Glob, Grep, Read, Bash(bunx biome *), Bash(bun remove *), Bash(biome migrate *), Edit, Write, TodoWrite, WebFetch, WebSearch
---

# Biome Tooling

Biome formats, lints and sorts imports with one binary and one config. It
handles JS, TS, JSX, JSON, CSS, GraphQL, Markdown and YAML. HTML formatting and
full Vue, Svelte and Astro support are off by default and experimental
([REFERENCE.md](REFERENCE.md#html-vue-svelte-and-astro)). Checked against Biome
2.6.

**A Biome 1.x config fails on 2.x.** `files.ignore`, `overrides[].include`,
top-level `organizeImports` and the `noConsoleLog` rule no longer exist, and an
unknown key is an error. `bunx biome migrate --write` rewrites all of them.

## When to Use This Skill

| Use this skill when... | Use the sibling instead when... |
|---|---|
| Configuring or running Biome | Replacing ESLint and Prettier → `migration-patterns-plugin:eslint-to-biome` |
| Scoping Biome to staged or changed files | Unused files, exports and packages → `knip-dead-code` |

Keep ESLint next to Biome when the project depends on ESLint plugins Biome has
no rules for, or on type-aware rules it does not cover.

## Installation

```bash
bun add --dev --exact @biomejs/biome
bunx biome init                 # writes biome.json for the installed version
```

Pin the exact version: even a patch release can change formatting or lint
results. To upgrade, install `@biomejs/biome@latest` the same way, then run
`bunx biome migrate --write` and read its output for manual steps.

`bunx biome` (or the npx form) needs the package installed in the project. Without
it, the runner fetches `biome` from npm, an unrelated environment-variable tool. For a
one-off run use `bunx @biomejs/biome@<version> check`.

## Essential Commands

```bash
bunx biome check src/                    # format + lint + import order, no changes
bunx biome check --write src/            # apply safe fixes
bunx biome check --write --unsafe src/   # also fixes that can change behaviour
bunx biome ci src/                       # read-only, for CI
bunx biome format --write src/
bunx biome lint --write src/
bunx biome explain noUnusedVariables     # one rule's docs, category and severity
```

## Configuration (biome.json)

```json
{
  "$schema": "./node_modules/@biomejs/biome/configuration_schema.json",
  "vcs": {
    "enabled": true,
    "clientKind": "git",
    "useIgnoreFile": true
  },
  "files": {
    "includes": ["**", "!**/dist", "!**/coverage", "!**/*.gen.ts"]
  },
  "formatter": {
    "indentStyle": "space",
    "indentWidth": 2,
    "lineWidth": 100
  },
  "linter": {
    "rules": {
      "preset": "recommended",
      "correctness": {
        "noUnusedVariables": "error",
        "noUnusedImports": "error"
      }
    }
  }
}
```

- The local `$schema` path always matches the installed version.
- `includes` starts with `**`; each `!` entry removes files. With only `!`
  entries nothing is included. The last match wins, so a `**` after a `!` entry
  brings the files back. Write folders without a trailing slash: `!gen/` excludes
  nothing inside `gen`.
- `!` files are still indexed for project and type-aware rules. `!!**/dist` keeps
  Biome from reading them at all; use it for large build output.
- Biome also reads `biome.jsonc`, `.biome.json` and `.biome.jsonc`. Look for all
  four before creating a config.
- `useIgnoreFile` applies `.gitignore`, so build output listed there needs no
  second entry.
- Import sorting is an assist action and is on by default. To turn it off:
  `"assist": { "actions": { "source": { "organizeImports": "off" } } }`.
- The formatter defaults to tabs.

## Warnings Do Not Fail the Run

Many recommended rules, `noUnusedVariables` and `noExplicitAny` among them,
report at `warn`. `check`, `lint` and `ci` exit 0 when only warnings remain. To
block on them, raise the rule to `"error"` or pass `--error-on-warnings`. Rules
at `info`, `useFlatMap` for example, never fail the run, even with that flag.

`--write` applies safe fixes only. The fixes for `noUnusedImports` and
`noUnusedVariables` are unsafe, so unused imports stay until `--unsafe`, or until
the rule sets `"fix": "safe"` beside its `level`.

## Rule Groups

| Group | Purpose | Examples |
|----------|---------|---------------|
| `correctness` | Code that is wrong or unused | `noUnusedVariables`, `useHookAtTopLevel` |
| `suspicious` | Code that is probably wrong | `noExplicitAny`, `noDoubleEquals`, `noConsole`, `noVar` |
| `style` | Consistent style | `useConst`, `noNonNullAssertion` |
| `complexity` | Simpler equivalents | `noForEach`, `useFlatMap` |
| `performance` | Slow patterns | `noAccumulatingSpread` |
| `a11y` | Accessibility | `noSvgWithoutTitle`, `useAltText` |
| `security` | Vulnerabilities | `noDangerouslySetInnerHtml` |

`noForEach`, `noConsole` and `noVar` are not in the recommended preset; name
them to enable them. `nursery` rules are always opt-in and can change in any
release.

Framework rules (React, Next, Vue, Vitest, Playwright and others) belong to
domains. Biome turns on a domain's recommended rules when it finds the dependency
in `package.json`; `linter.domains` sets one to `"recommended"`, `"all"` or
`"none"`. The `project` and `types` domains scan the whole project and are never
turned on by a dependency. `noFloatingPromises` is still in `nursery`, so
`"types": "recommended"` does not enable it; name it under `rules.nursery`.

## Suppressions

```ts
// biome-ignore lint/suspicious/noExplicitAny: third-party callback type
```

The reason after the colon is required. `biome-ignore-all` at the top of a file
covers the file; `biome-ignore-start` and `biome-ignore-end` cover a range. To
adopt a rule in existing code, suppress what is there and fix it over time:

```bash
bunx biome lint --suppress --reason="TODO: fix after adopting Biome" src/
```

## Scope a Run to Changed Files

Both scopes need the `vcs` block from [Configuration](#configuration-biomejson).

| Scope | Command | Notes |
|-------|---------|-------|
| Staged files only (pre-commit) | `bunx biome check --staged --reporter=concise` | Not available on `biome ci` |
| Committed changes vs a base | `bunx biome check --changed --since=main --reporter=concise` | `--since` overrides `vcs.defaultBranch`; without it, set `defaultBranch`. In CI, check out with `fetch-depth: 0` |

`--changed` compares committed changes only (staged and unstaged edits are
excluded), and it does not follow imports: a changed exported type can break a
file that is not in the diff. Run a full `biome check` before merging when
exports change.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Compact diagnostics | `bunx biome check --reporter=concise src/` |
| Counts per rule and file | `bunx biome check --reporter=summary src/` |
| Errors only | `bunx biome check --diagnostic-level=error --reporter=concise src/` |
| Limited output | `bunx biome check --max-diagnostics=10 src/` |
| One rule | `bunx biome lint --only=suspicious/noExplicitAny src/` |
| GitHub annotations | `bunx biome ci src/` (automatic on GitHub Actions) |
| JSON output | `bunx biome check --reporter=json src/` |
| No matching files is fine | `bunx biome check --no-errors-on-unmatched src/` |
| Which config and version ran | `bunx biome rage` |

Production config, monorepos, overrides, editors, hooks, CI and troubleshooting:
[REFERENCE.md](REFERENCE.md).

## References

- Configuration: https://biomejs.dev/reference/configuration/
- Rules: https://biomejs.dev/linter/
- Suppressions: https://biomejs.dev/guides/suppressions/
- Upgrade: https://biomejs.dev/installation/upgrade-biome/
