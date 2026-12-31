# migration-patterns-plugin

Moving a project from one tool to another: when to remove the old one, and automated migrations for linters, formatters and type checkers.

## Skills

### Migration Discipline

| Skill | Description |
|-------|-------------|
| `tool-migration-cutover` | Gate removal of the incumbent tool on a positive operational signal from the replacement — and spot the mirror failure, a leftover still wired and fighting the new tool |

### Automated Tooling Migrations

| Skill | Invocation | Description |
|-------|-----------|-------------|
| `mypy-to-ty` | `/migration-patterns:mypy-to-ty` | Migrate from mypy to ty (Astral's type checker) |
| `black-to-ruff-format` | `/migration-patterns:black-to-ruff-format` | Migrate from black to ruff's formatter |
| `flake8-to-ruff` | `/migration-patterns:flake8-to-ruff` | Migrate from flake8/isort to ruff linting |
| `eslint-to-biome` | `/migration-patterns:eslint-to-biome` | Migrate from ESLint/Prettier to Biome |

## Tooling Migration Skills

These skills automate common Python and TypeScript tooling migrations. Each migration:
- Audits the current state
- Updates `.pre-commit-config.yaml`
- Migrates configuration in `pyproject.toml` / `biome.json`
- Removes old dependencies
- Verifies the migration with a dry run

All four skills are invoked by `/configure:repo` via `AskUserQuestion` when the corresponding migration pattern is detected — they are not run automatically.

### mypy → ty

Replaces the `mirrors-mypy` pre-commit hook with the official `astral-sh/ty-pre-commit` hook. Translates `[tool.mypy]` config to `[tool.ty.*]`.

### black → ruff-format

Replaces `psf/black` pre-commit hook with `ruff-format`. Migrates `[tool.black]` config to `[tool.ruff.format]`. Near-identical output.

### flake8/isort → ruff

Replaces `pycqa/flake8` and `PyCQA/isort` hooks with a single `ruff-check` hook. Migrates rule configuration and import-sort settings.

### ESLint → Biome

Replaces `.eslintrc*` and Prettier configs with `biome.json`. Updates pre-commit hooks and `package.json` scripts. Flags plugins without Biome equivalents (e.g., `eslint-plugin-jsx-a11y`) for manual review.

## Migration Discipline

### tool-migration-cutover

"Config exists" and "config works" are different claims, and the gap between them is where coverage silently drops to zero. This skill gates removal of the incumbent on a positive operational signal from the replacement (a successful runner execution, a side effect on the target repo, a token actually minted *and used*), and stages the deprecation as a draft until that signal lands. It also covers the mirror failure — the old tool left wired, reformatting correct code on every commit.

**Use when:** Removing Dependabot after adopting Renovate, retiring a PAT for a GitHub App, replacing a linter/formatter/CI runner, or when a 3-line edit produces a 400-line diff.

## Integration with /configure:repo

The end-to-end driver `/configure:repo` detects migratable patterns and offers each migration via `AskUserQuestion`. Users choose which migrations to apply.

## Installation

```bash
claude plugin marketplace add laurigates/claude-plugins
claude plugin install migration-patterns-plugin@laurigates-claude-plugins
```
