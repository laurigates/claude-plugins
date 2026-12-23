# Biome Tooling - Reference

Detailed reference material for Biome formatter and linter.

## Recommended Production Setup

Accepted by Biome 2.6:

```json
{
  "$schema": "./node_modules/@biomejs/biome/configuration_schema.json",
  "vcs": {
    "enabled": true,
    "clientKind": "git",
    "useIgnoreFile": true,
    "defaultBranch": "main"
  },
  "files": {
    "includes": ["**", "!**/dist", "!**/.next", "!**/coverage"]
  },
  "formatter": {
    "indentStyle": "space",
    "indentWidth": 2,
    "lineWidth": 100,
    "lineEnding": "lf"
  },
  "linter": {
    "rules": {
      "preset": "recommended",
      "suspicious": {
        "noExplicitAny": "error",
        "noConsole": {
          "level": "warn",
          "options": { "allow": ["error", "warn"] }
        }
      },
      "style": {
        "noNonNullAssertion": "warn",
        "useConst": "error"
      },
      "correctness": {
        "noUnusedVariables": "error",
        "noUnusedImports": "error"
      }
    }
  },
  "javascript": {
    "formatter": {
      "quoteStyle": "single",
      "semicolons": "asNeeded",
      "arrowParentheses": "asNeeded"
    }
  },
  "overrides": [
    {
      "includes": ["**/*.test.ts", "**/*.spec.ts"],
      "linter": {
        "rules": {
          "suspicious": {
            "noExplicitAny": "off"
          }
        }
      }
    },
    {
      "includes": ["scripts/**/*.ts"],
      "linter": {
        "rules": {
          "suspicious": {
            "noConsole": "off"
          }
        }
      }
    }
  ]
}
```

A pattern without `**/` matches at the project root only: `*.test.ts` does not
reach `src/a.test.ts`.

### Moving from 1.x

`bunx biome migrate` previews the changes and `--write` applies them:

| 1.x | 2.x |
|---|---|
| `files.ignore: ["dist"]` | `files.includes: ["**", "!**/dist"]` |
| `overrides[].include` / `ignore` | `overrides[].includes` |
| `"organizeImports": { "enabled": true }` | `assist.actions.source.organizeImports: "on"` (the default) |
| `suspicious/noConsoleLog` | `suspicious/noConsole` |
| `linter.rules.recommended: true` | `linter.rules.preset: "recommended"` |

The migrated `noConsole` has `"allow": ["log"]`, which permits the call the old
rule reported. Set the `allow` list yourself.

### Severity levels

`"error"` fails the run. `"warn"` is printed and exits 0, unless
`--error-on-warnings` is passed. `"info"` always exits 0. `"on"` uses the rule's
own default. A whole group takes a severity too: `"a11y": "off"`.

### Monorepos

The root `biome.json` holds the shared settings. A package that differs has its
own file, which must not be a second root:

```json
{
  "root": false,
  "extends": "//",
  "linter": { "rules": { "suspicious": { "noConsole": "off" } } }
}
```

- `"extends": "//"` inherits the root config and implies `"root": false`. Leave
  it out, and keep `"root": false`, for a package that inherits nothing.
- Without either, Biome stops with `Found a nested root configuration`. For a
  vendored project or submodule, exclude the folder in `files.includes` instead.
- One run from the root applies every nested config.

### HTML, Vue, Svelte and Astro

By default Biome does not format HTML, and it lints only the script part of
`.vue`, `.svelte` and `.astro` files. Without the template it reports variables
used only there as unused. Either turn on the experimental support:

```json
{
  "html": {
    "experimentalFullSupportEnabled": true,
    "formatter": { "enabled": true }
  }
}
```

or set `noUnusedVariables`, `noUnusedImports`, `useConst` and `useImportType` to
`"off"` in an override for those files.

## Editor Integration

### VS Code

**Install extension:**
```bash
code --install-extension biomejs.biome
```

**Settings (.vscode/settings.json):**
```json
{
  "[javascript]": {
    "editor.defaultFormatter": "biomejs.biome",
    "editor.formatOnSave": true,
    "editor.codeActionsOnSave": {
      "source.fixAll.biome": "explicit",
      "source.organizeImports.biome": "explicit"
    }
  },
  "[typescript]": {
    "editor.defaultFormatter": "biomejs.biome",
    "editor.formatOnSave": true,
    "editor.codeActionsOnSave": {
      "source.fixAll.biome": "explicit",
      "source.organizeImports.biome": "explicit"
    }
  },
  "[json]": {
    "editor.defaultFormatter": "biomejs.biome",
    "editor.formatOnSave": true
  }
}
```

### Neovim (0.11+)

nvim-lspconfig ships the `biome` server definition:

```lua
vim.lsp.enable('biome')

vim.api.nvim_create_autocmd('BufWritePre', {
  callback = function(args)
    vim.lsp.buf.format({ bufnr = args.buf, name = 'biome' })
  end,
})
```

### JetBrains IDEs

- Settings > Plugins > Search "Biome" > Install
- On the Biome settings page, enable "Enable LSP-based code formatting"
- For save actions, enable "Run format on save", "Run safe fixes on save" and
  "Sort import on save"

## Pre-commit Hook Setup

**Using Husky + lint-staged:**

```bash
# Install dependencies
bun add --dev husky lint-staged

# Initialize husky
bunx husky init
```

**package.json:**
```json
{
  "scripts": {
    "prepare": "husky"
  },
  "lint-staged": {
    "*": [
      "biome check --write --no-errors-on-unmatched --files-ignore-unknown=true"
    ]
  }
}
```

**.husky/pre-commit:**
```bash
#!/usr/bin/env sh
bunx lint-staged
```

**Using pre-commit or prek:**

A local hook runs the Biome pinned in `package.json`:

```yaml
# .pre-commit-config.yaml
repos:
  - repo: local
    hooks:
      - id: biome-check
        name: biome check
        entry: npx --no-install @biomejs/biome check --write --files-ignore-unknown=true --no-errors-on-unmatched
        language: system
        types: [text]
        files: "\\.(jsx?|tsx?|[cm][jt]s|jsonc?|css)$"
```

In a repo with no `package.json`, use the mirror. Its tag installs the Biome of
the same number, so `additional_dependencies` is not needed:

```yaml
repos:
  - repo: https://github.com/biomejs/pre-commit
    rev: v2.6.11
    hooks:
      - id: biome-check
```

`biome-check` writes fixes; `biome-ci` only reports.

## CI/CD Integration

### GitHub Actions

```yaml
name: Biome Check
on:
  push:
    branches: [main]
  pull_request:

jobs:
  biome:
    name: Format & Lint
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - uses: oven-sh/setup-bun@v2.2.0
        with:
          bun-version: latest

      - name: Install dependencies
        run: bun install --frozen-lockfile

      - name: Run Biome
        run: bunx biome ci .
```

On GitHub Actions `biome ci` prints annotations without a `--reporter` flag. When
the config extends nothing from `node_modules`, `biomejs/setup-biome` can replace
the Bun and install steps: it installs the version found in the lockfile or
`package.json`, and the last step becomes `biome ci .`.

For `biome ci --changed`, set `fetch-depth: 0` on the checkout: the default
fetches one commit and leaves no base to compare against.

### GitLab CI

```yaml
biome:
  image: oven/bun:latest
  stage: test
  script:
    - bun install --frozen-lockfile
    - bunx biome ci --reporter=default --reporter=gitlab --reporter-file=code-quality.json .
  artifacts:
    reports:
      codequality: code-quality.json
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
```

The `gitlab` reporter writes the Code Quality report; `default` keeps the
readable log. Never name the report `biome.json`: it overwrites the config.

## Migration Strategies

### From ESLint + Prettier

Migrate the settings before deleting the old configs: `biome migrate` reads
them, and ESLint has to be installed to resolve its plugins.

```bash
bun add --dev --exact @biomejs/biome
bunx biome init
bunx biome migrate eslint --write
bunx biome migrate prettier --write
bunx biome check --write .

# Once the result is reviewed
bun remove eslint prettier eslint-config-prettier
```

Then delete the ESLint and Prettier config files and point the `format`, `lint`
and `check` scripts at Biome. Commit the reformatting on its own and list that
commit in `.git-blame-ignore-revs`.

### Side by side

Give each tool its own files, so they never format the same one:

```json
{
  "scripts": {
    "lint": "biome check src/ && eslint 'legacy/**/*.js'"
  }
}
```

## Troubleshooting

| Symptom | Check |
|---|---|
| `Found an unknown key` | A 1.x config. Run `bunx biome migrate --write` |
| `No files were processed` | `bunx biome check --verbose <path>` lists the processed files. Look for `includes` without `**`, or a path in `.gitignore` |
| The editor formats differently from the CLI | The extension uses another Biome version. `bunx biome rage` prints the CLI's version and config path |
| A rule does not fire | `bunx biome explain <rule>` shows whether it is recommended and at which severity |
| Slow run | Exclude build output with `!!**/dist`, then try `"project": "none"` and `"types": "none"` under `linter.domains`. `bunx biome lint --profile-rules src/` times each rule, `--profile-type-inference` the type inference |
| `couldn't find an ignore file` | `useIgnoreFile` is on and the folder has no `.gitignore`. Add one |
| `Found a nested root configuration` | See [Monorepos](#monorepos) |
| `bunx biome` does not behave like Biome | `@biomejs/biome` is not installed here, so npm's unrelated `biome` ran |
| Neovim: no client attached | `:checkhealth vim.lsp` |
