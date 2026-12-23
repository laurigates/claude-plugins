---
name: eslint-to-biome
description: "Migrate JS/TS linting from ESLint+Prettier to Biome. Use when .eslintrc* or eslint.config.* exists and no biome.json is present."
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(find *), Bash(test *), Bash(npx *), Bash(bun *), Bash(biome migrate *), Bash(npm install *), AskUserQuestion, TodoWrite
model: sonnet
effort: medium
args: "[--check-only] [--fix]"
argument-hint: "[--check-only] [--fix]"
created: 2026-04-14
modified: 2026-12-22
reviewed: 2026-12-22
---

# /migration-patterns:eslint-to-biome

Migrate from [ESLint](https://eslint.org/) (and optionally [Prettier](https://prettier.io/)) to [Biome](https://biomejs.dev/) — a fast, unified linter and formatter for JavaScript/TypeScript written in Rust. Migrates configuration, updates pre-commit hooks, and removes old dependencies.

## When to Use This Skill

| Use this skill when... | Keep ESLint when... |
|------------------------|---------------------|
| `biome.json` does not exist yet | You rely on ESLint rules Biome does not have (`biome migrate eslint` lists them) |
| `.eslintrc*` or `eslint.config.*` exists | CI requires ESLint's exit codes specifically |
| You also want to replace Prettier with Biome formatter | Team has invested in custom ESLint rules |
| Using TypeScript and want a single tool | |

> **Important:** Biome 2 has rules from typescript-eslint, `react-hooks`, `jsx-a11y`, `import`, `unicorn` and others, but not every rule of each. `biome migrate eslint` prints which of the project's own rules it moved and which it has no counterpart for; decide from that list, not from plugin names. Custom rules can be rewritten as GritQL plugins.

## Context

- ESLint configs: !`find . -maxdepth 2 \( -name '.eslintrc' -o -name '.eslintrc.js' -o -name '.eslintrc.cjs' -o -name '.eslintrc.json' -o -name '.eslintrc.yaml' -o -name '.eslintrc.yml' -o -name 'eslint.config.js' -o -name 'eslint.config.mjs' -o -name 'eslint.config.ts' \)`
- Prettier configs: !`find . -maxdepth 2 \( -name '.prettierrc' -o -name '.prettierrc.js' -o -name '.prettierrc.json' -o -name 'prettier.config.js' \)`
- Biome config: !`find . -maxdepth 2 \( -name 'biome.json' -o -name 'biome.jsonc' -o -name '.biome.json' -o -name '.biome.jsonc' \)`
- package.json: !`find . -maxdepth 1 -name 'package.json'`
- Pre-commit config: !`find . -maxdepth 1 -name '.pre-commit-config.yaml'`

## Parameters

| Parameter | Description |
|-----------|-------------|
| `--check-only` | Report what would change without modifying files |
| `--fix` | Apply migration automatically |

## Execution

Execute this ESLint-to-Biome migration:

### Step 1: Audit current ESLint/Prettier configuration

1. Read all ESLint config files found in context.
2. Read Prettier config files if present.
3. Check package.json for `eslint*` and `prettier*` dependencies.
4. Report findings:
   ```
   ESLint → Biome migration audit
   ================================
   ESLint config:    .eslintrc.json (N rules, plugins: [...])
   Prettier config:  .prettierrc (printWidth=N, singleQuote=true)
   ESLint plugins:   eslint-plugin-import, @typescript-eslint, ...
   Biome support:    N of M rules migrate; unsupported: no-restricted-syntax, ...
   biome.json:       NOT PRESENT
   ```
   For the support line, run the migration without `--write`; it changes nothing but needs a `biome.json` to exist, so do this in a scratch copy when there is none:
   ```bash
   npx @biomejs/biome migrate eslint
   ```
   If `--check-only`, stop here.

### Step 2: Check rule coverage

The migration output names the unsupported rules. As orientation per plugin:

| ESLint plugin | Biome equivalent |
|---------------|-----------------|
| `@typescript-eslint` | Most syntactic rules. Type-aware ones (`no-floating-promises`, …) are mostly in `nursery` and migrate only with `--include-nursery` |
| `eslint-plugin-import` | `correctness/noUndeclaredDependencies`, `correctness/noUnusedImports`, `suspicious/noImportCycles`; ordering is the `organizeImports` assist |
| `eslint-plugin-unicorn` | Biome has partial coverage via `style/` rules |
| `eslint-plugin-jsx-a11y` | The `a11y/` group |
| `eslint-plugin-react-hooks` | `correctness/useHookAtTopLevel` and `correctness/useExhaustiveDependencies`; no counterpart to its React Compiler rules |
| `eslint-plugin-security` | Partial coverage in Biome `security/` rules |

If rules the project relies on are unsupported, ask the user whether to proceed with a partial migration (keep ESLint only for those rules). If the user declines, abort.

### Step 3: Create biome.json

Install Biome, then let it import both configurations. ESLint and its plugins must still be installed, because Biome loads the shared configs they provide:

```bash
npm install --save-dev --save-exact @biomejs/biome
npx @biomejs/biome init
npx @biomejs/biome migrate eslint --write     # add --include-inspired for close matches
npx @biomejs/biome migrate prettier --write
npx @biomejs/biome migrate stylelint --write  # only with a Stylelint config; JSON or JS, not YAML
```

The output lists the rules that need `--include-inspired` or `--include-nursery`, and the ones with no counterpart. Nursery rules can change in any release, so add them only when the project depends on them.

Read the result before going on:

- Ignore patterns must be negated in `includes` (`"!**/dist"`). Biome 2.6.11 wrote an `ignorePatterns` entry from `.eslintrc.json` as a plain `"**/dist"`, which ignores nothing.
- `includes` must have one `"**"`, first. A second one, written when two sources are merged (`.eslintignore` or Stylelint on top of the ESLint config), re-includes every file that an earlier `!` entry removed: `["**", "!gen/**", "**", "!dist/**"]` lints `gen/`. Delete it.
- A folder pattern has no trailing slash: `"!gen/"` excludes nothing inside `gen`.
- `vcs.enabled` and `vcs.useIgnoreFile` must be `true` to keep skipping `.gitignore`d files, as Prettier did.
- `"preset": "none"` means only the migrated rules run. Set `"recommended"` to also get Biome's defaults.

If loading fails on a cyclic reference, comment out the plugins and shared configs, migrate, and restore them one at a time to find the one responsible. If the ESLint config cannot be loaded at all, start from this and carry the rules over by hand:

```json
{
  "$schema": "./node_modules/@biomejs/biome/configuration_schema.json",
  "linter": {
    "rules": {
      "preset": "recommended"
    }
  },
  "formatter": {
    "enabled": true,
    "indentStyle": "space",
    "indentWidth": 2,
    "lineWidth": 80
  },
  "javascript": {
    "formatter": {
      "quoteStyle": "double",
      "trailingCommas": "all",
      "semicolons": "always"
    }
  }
}
```

In that case adjust these defaults to match the Prettier config found in Step 1:
- `lineWidth` → from `printWidth`
- `quoteStyle` → from `singleQuote: true` → `"single"`
- `trailingCommas` → from `trailingComma: "es5"` → `"es5"`
- `semicolons` → from `semi: false` → `"asNeeded"`
- `indentStyle` → from `useTabs: true` → `"tab"`

### Step 4: Update package.json

1. Remove ESLint and Prettier dev dependencies (if doing full migration):
   ```
   "devDependencies": {
     remove: eslint, @typescript-eslint/parser, @typescript-eslint/eslint-plugin,
             eslint-plugin-import, prettier, eslint-config-prettier, eslint-plugin-prettier
     keep: eslint and the plugins of the unsupported rules (if partial migration)
   }
   ```
2. Check that `@biomejs/biome` is pinned to an exact version, not a range.
3. Update scripts in package.json:
   ```json
   {
     "scripts": {
       "lint": "biome check .",
       "lint:fix": "biome check --write .",
       "format": "biome format --write ."
     }
   }
   ```

### Step 5: Update .pre-commit-config.yaml (if present)

Remove any ESLint/Prettier pre-commit hooks. Add Biome:

```yaml
- repo: local
  hooks:
    - id: biome-check
      name: biome check
      entry: npx --no-install @biomejs/biome check --write --files-ignore-unknown=true --no-errors-on-unmatched
      language: system
      types: [text]
      files: "\\.(jsx?|tsx?|[cm][jt]s|jsonc?|css)$"
```

It runs the version pinned in `package.json`, so there is no second pin to bump.

### Step 6: Delete old config files

Remove ESLint and Prettier config files (unless keeping ESLint for unsupported plugins — in that case, keep `.eslintrc` but note Biome replaces most rules):
- `.eslintrc*` → delete (if full migration)
- `eslint.config.*` → delete (if full migration)
- `.prettierrc*` → delete
- `.eslintignore`, `.prettierignore` → delete; `migrate` moved their patterns to `linter.includes` and `formatter.includes`. For a hand-written config, add them to `files.includes` as `"!…"` entries

### Step 7: Verify migration

Run Biome to confirm it works:

```bash
npx @biomejs/biome check .
# or with bun:
bunx @biomejs/biome check .
```

Address any errors that weren't caught by ESLint (Biome may surface additional issues). Errors on first run are expected — fix them, turn the rule off in `biome.json`, or suppress the existing ones and fix them later with `npx @biomejs/biome lint --suppress --reason="TODO: fix after adopting Biome"`. Warnings do not fail the run; use `"error"` for rules that must block.

### Step 8: Report

Print a summary:

```
ESLint → Biome migration complete
===================================
biome.json                CREATED
package.json              UPDATED (added @biomejs/biome, removed eslint/prettier)
.eslintrc.json            DELETED / KEPT (partial migration)
.prettierrc               DELETED
.pre-commit-config.yaml   UPDATED (added biome-check hook)

Partial migration note (if applicable):
  Kept ESLint for: no-restricted-syntax, ... (no Biome counterpart).

Files to stage:
  git add biome.json package.json .pre-commit-config.yaml
  git add <deleted config files>
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Audit only | `/migration-patterns:eslint-to-biome --check-only` |
| Apply migration | `/migration-patterns:eslint-to-biome --fix` |
| Check with Biome | `npx @biomejs/biome check .` |
| Format with Biome | `npx @biomejs/biome format --write .` |

## Quick Reference

| Item | Value |
|------|-------|
| Biome docs | https://biomejs.dev/ |
| ESLint migration guide | https://biomejs.dev/installation/migrate-from-other-tools/ |
| Suppressions | https://biomejs.dev/guides/suppressions/ |
| Rule sources (ESLint rule → Biome rule) | https://biomejs.dev/linter/rules-sources/ |
| Pre-commit hook | `biomejs/pre-commit` |

## See Also

- `/migration-patterns:black-to-ruff-format` — Python formatter migration (analogous pattern)
- `/configure:repo` — End-to-end repo config driver
