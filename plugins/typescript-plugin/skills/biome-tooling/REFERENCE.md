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

`"error"` fails the run. `"warn"` and `"info"` are printed and exit 0, unless
`--error-on-warnings` is passed. `"on"` uses the rule's own default.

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
- Settings > Languages & Frameworks > Biome
- Enable "Run Biome on save"
- Set Biome executable path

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
    "*.{js,ts,jsx,tsx,json}": [
      "biome check --write --no-errors-on-unmatched"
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

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/biomejs/pre-commit
    rev: v2.6.11
    hooks:
      - id: biome-check
        additional_dependencies: ["@biomejs/biome@2.6.11"]
```

`biome-check` writes fixes; `biome-ci` only reports. Keep the version equal to
the one in `package.json`, or the hook and `bunx biome` format differently.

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
        run: bunx biome ci --reporter=github
```

### GitLab CI

```yaml
biome:
  image: oven/bun:latest
  stage: test
  script:
    - bun install --frozen-lockfile
    - bunx biome ci src/
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
```

`--reporter=gitlab --reporter-file=biome.json` writes a Code Quality report.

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
| Slow run | `bunx biome lint --profile-rules src/` times each rule |
| Neovim: no client attached | `:checkhealth vim.lsp` |
