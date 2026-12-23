---
created: 2025-12-16
modified: 2026-12-22
reviewed: 2026-12-22
name: knip-dead-code
description: "Knip dead-code detector for JS/TS: unused files, deps, exports, types. Use when cleaning up codebases, finding dead exports, or enforcing dependency hygiene in CI."
user-invocable: false
allowed-tools: Glob, Grep, Read, Bash(bunx knip *), Edit, Write, TodoWrite, WebFetch, WebSearch
---

# Knip Dead Code Detection

Knip follows imports from a project's entry files and reports files,
dependencies, exports and types that nothing reaches. Checked against Knip 6.57,
which needs Node 20.19+ or 22.12+.

## When to Use This Skill

| Use this skill when... | Use the sibling instead when... |
|---|---|
| Finding unused files, exports or packages in a JS/TS project | Setting Knip up in a repo with CI and hooks → `configure-plugin:configure-dead-code` |
| Failing CI on new unused code | Unused variables inside one file → `biome-tooling` |

Knip sees static imports only. Unused CSS, code behind runtime conditions and
bundle size need other tools.

## Basic Usage

```bash
bun add --dev knip typescript @types/node

bunx knip                                # everything; exits 1 on any issue
bunx knip --dependencies                 # packages, unlisted imports, binaries
bunx knip --exports                      # exports, types, enum members, duplicates
bunx knip --files
bunx knip --production                   # shipped code only: no tests, no devDependencies
bunx knip --workspace packages/web       # by name, directory or glob
bunx knip --trace-export formatDate      # where one export is used
```

## Configuration

Start without a config file. Knip reads entry points from `package.json`
(`main`, `exports`, `bin`, scripts), and its plugins add those of the
frameworks and test runners it finds. Add `knip.json` or `knip.ts` only for what
the report gets wrong:

```json
{
  "$schema": "https://unpkg.com/knip@6/schema.json",
  "entry": ["scripts/*.ts"],
  "project": ["src/**/*.ts", "scripts/**/*.ts"],
  "ignoreDependencies": ["@acme/runtime-only"],
  "ignoreBinaries": ["npm-check-updates"]
}
```

- **`entry` is where tracing starts; `project` is the set that must be
  reached.** A file in `project` that no entry imports is reported as unused.
- **Report too long? Add the missing entry, not an `ignore`.** One unlisted
  entry file makes everything it imports look unused.
- **Do not put test files in `ignore`.** The test-runner plugin already treats
  them as entries, and `--production` leaves them out.
- An unknown key is an error (`Invalid input (unrecognized_keys: …)`).

## Keep One Export on Purpose

Use a JSDoc tag. Knip has no ignore comment of its own.

```typescript
/** @public */
export const apiVersion = 3;      // never reported

/** @internal */
export const resetForTests = () => {};  // not reported with --production
```

## Reading the Report

```
Unused files (1)
src/legacy.ts
Unused devDependencies (1)
left-pad  package.json:12:6
Unused exports (1)
formatDate  src/utils.ts:58:14
Unused exported types (1)
UserRole  type  src/types.ts:12:13
```

| Section | Action |
|------|--------|
| Unused files | Delete, or add as an `entry` if something outside the import graph loads it |
| Unused dependencies | Remove; first check for use in a config file Knip has no plugin for |
| Unlisted dependencies or binaries | Used but missing from `package.json`: add it |
| Unused exports, exported types | Drop the `export` keyword if the file uses it, else delete it |
| Duplicate exports | One value exported under two names: keep one |

Fix files and dependencies first. Removing a file often clears many export
findings.

## Automatic Fixes

`bunx knip --fix` edits source files and `package.json`. Commit first, limit it
with `--fix-type exports,types`, and read the diff: it removes the `export`
keyword and leaves the now-unused code for the linter. Files are deleted only
with `--allow-remove-files`.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| One line per file | `bunx knip --reporter compact` |
| Machine-readable | `bunx knip --reporter json` |
| Look without failing the shell call | `bunx knip --no-exit-code` |
| Cap a long report | `bunx knip --max-show-issues 20` |
| Accept today's issues, block new ones | `bunx knip --suppress-all`, then `bunx knip` |
| Repeat runs | `bunx knip --cache` |
| Which files and plugins it picked | `bunx knip --debug` |

Commit the generated `.knip-suppressions.json`. Knip has no changed-files mode,
because whether an export is unused depends on the
whole project; on a pull request the suppressions file does that job.

Plugins, monorepos, CI and false positives: [REFERENCE.md](REFERENCE.md).

## References

- Configuration: https://knip.dev/reference/configuration
- CLI: https://knip.dev/reference/cli
- Plugins: https://knip.dev/reference/plugins
