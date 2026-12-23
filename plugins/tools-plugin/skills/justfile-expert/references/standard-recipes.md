# Justfile Expert — Standard and Workflow Recipes

The recipe set and layout every project justfile should carry, for [SKILL.md](../SKILL.md). The full golden template lives in [REFERENCE.md](../REFERENCE.md). `configure-plugin:configure-justfile` audits a project against the same conventions.

## Semantic Workflow Recipes

Standard composite recipes with defined meanings:

| Recipe | Composition | Purpose |
|--------|-------------|---------|
| `lint` | linter + `format-check` | Read-only; the same commands as the CI lint job |
| `check` | `lint` + `typecheck` | Code quality only, no tests |
| `pre-commit` | `check` + `test-unit` | Fast, non-mutating validation |
| `ci` | `check` + `test-coverage` + `build` | Full CI simulation |
| `clean` | Remove build artifacts | Partial cleanup |
| `clean-all` | `clean` + remove deps/caches | Full cleanup |

`check` is always this composite. A framework's own check command gets a
prefixed name (`django-check` for `manage.py check`), and a type check is
`typecheck`, so `check` never means two things across repos.

```just
# Composite: code quality only (no tests)
[group("quality")]
check: lint typecheck

# Pre-commit checks (fast, non-mutating)
[group("quality")]
pre-commit: check test-unit
    @echo "Pre-commit checks passed"

# Full CI simulation
[group("quality")]
ci: check test-coverage build
    @echo "CI simulation passed"

# Clean build artifacts
[group("build")]
clean:
    rm -rf dist build .next

# Clean everything including deps
[group("build")]
[confirm("Remove build output, node_modules and .venv? [y/N]")]
clean-all: clean
    rm -rf node_modules .venv __pycache__
```

## Standard Recipes

Every project should provide these standard recipes, grouped with `[group("…")]`:

```just
# Justfile - Project task runner
# Run `just` to see available recipes

set dotenv-load
set positional-arguments

# List recipes
[private]
default:
    @just --list

# Start development environment
[group("dev")]
dev:
    # bun run dev / uv run uvicorn app:app --reload / skaffold dev

# Build for production
[group("build")]
build:
    # bun run build / cargo build --release / uv build

# Clean build artifacts
[group("build")]
clean:
    # rm -rf dist build .next

# Run linter and format check (read-only)
[group("quality")]
lint: format-check
    # bun run lint / uv run ruff check .

# Auto-fix lint issues
[group("quality")]
lint-fix:
    # bun run lint:fix / uv run ruff check --fix .

# Format code (mutating)
[group("quality")]
format *args:
    # bun run format "$@" / uv run ruff format "$@"

# Check formatting without modifying (non-mutating)
[group("quality")]
format-check *args:
    # bun run format:check "$@" / uv run ruff format --check "$@"

# Type checking
[group("quality")]
typecheck:
    # bunx tsc --noEmit / uv run basedpyright

# Run all tests
[group("test")]
test *args:
    # bun test "$@" / uv run pytest "$@"

# Run unit tests only
[group("test")]
test-unit *args:
    # bun test --grep unit "$@" / uv run pytest -m unit "$@"
```

`default` lists the recipes; a separate `help` recipe is optional
(`alias help := default`). Arguments pass through as `"$@"` under
`set positional-arguments`, never as `{{args}}`, which re-splits a quoted
argument (see SKILL.md, "Interpolation is UNQUOTED").

### Groups

Give every public recipe a `[group("…")]` so `just --list` renders the sections.
`####################` banners may still divide the file for a reader, but they
do not group the listing.

| Group | Recipes | Purpose |
|-------|---------|---------|
| **dev** | `dev`, `start`, `stop` | Core dev cycle |
| **build** | `build`, `clean`, `clean-all`, `docker-build` | Artifacts |
| **quality** | `lint`, `lint-fix`, `format`, `format-check`, `typecheck`, `check`, `pre-commit`, `ci` | Code standards and composites |
| **test** | `test`, `test-unit`, `test-integration`, `test-e2e`, `test-watch`, `test-coverage` | Test tiers |
| **deps** | `install`, `update` | Package management |
| **db** | `db-migrate`, `db-seed`, `db-reset`, `db-shell` | Data operations; `db-reset` carries `[confirm]` |
| **k8s** | `skaffold`, `dev-k8s` | Container orchestration |
| **docs** | `docs`, `docs-serve` | Project docs |
