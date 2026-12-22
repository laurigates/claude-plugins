# configure-justfile - Reference

Full Justfile templates, language-specific recipe bodies, project-type detection heuristics, and Makefile migration guidance.

## Justfile Template

### Universal Structure

```just
# Justfile for {{PROJECT_NAME}}
# Run `just` to see available recipes

set dotenv-load
set positional-arguments

# List recipes
[private]
default:
    @just --list

# Run linters and the format check (read-only, same commands as CI)
[group("quality")]
lint:
    {{LINT_COMMAND}}

# Fix lint findings and format code
[group("quality")]
format:
    {{FORMAT_COMMAND}}

# Run tests; extra arguments go to the test runner
[group("test")]
test *args:
    {{TEST_COMMAND}} "$@"

# Run the app with reload
[group("dev")]
dev:
    {{DEV_COMMAND}}

# Build project artifacts
[group("build")]
build:
    {{BUILD_COMMAND}}

# Remove caches and build output
[group("build")]
clean:
    {{CLEAN_COMMAND}}

# Start the service stack
[group("dev")]
start:
    {{START_COMMAND}}

# Stop the service stack
[group("dev")]
stop:
    {{STOP_COMMAND}}
```

Conventions the template encodes:

- **`default` lists recipes.** A separate `help` recipe is optional; if one is
  wanted, `alias help := default`.
- **`"$@"`, not `{{args}}`.** `{{args}}` is spliced into the line before the
  shell parses it, so a pytest selector passed as `-k "slow and not db"`
  reaches pytest as four words. With `set positional-arguments`, `"$@"` forwards each argument intact.
- **`lint` is read-only and includes the format check**, so a clean lint run
  means the CI lint job passes. `format` is the mutating counterpart.
- **`[group("…")]` on every public recipe.** `####` banners help a reader of the
  file but do not group `just --list`.
- **`[confirm("…")]` on recipes that destroy data**, for example:

  ```just
  # Drop and recreate the local database
  [group("db")]
  [confirm("Drop the local database? [y/N]")]
  db-reset:
      {{DB_RESET_COMMAND}}
  ```

### Language-Specific Commands

**Python (uv-based):**
```just
lint:
    uv run ruff check .
    uv run ruff format --check .

format:
    uv run ruff check --fix .
    uv run ruff format .

test *args:
    uv run pytest "$@"

dev:
    uv run uvicorn app:app --reload

# Package build; the container image is a separate recipe
build:
    uv build

docker-build:
    docker build -t {{PROJECT_NAME}} .

clean:
    find . -type f -name "*.pyc" -delete
    find . -type d -name "__pycache__" -exec rm -rf {} + 2>/dev/null || true
    rm -rf .pytest_cache .ruff_cache .coverage htmlcov dist build *.egg-info
```

**Node.js (Bun-based):**
```just
# Both scripts read-only; with Biome, `bunx biome ci .` covers both
lint:
    bun run lint
    bun run format:check

format:
    bun run format

test *args:
    bun run test "$@"

dev:
    bun run dev

build:
    bun run build

clean:
    rm -rf node_modules dist .next .turbo .cache
```

**Rust:**
```just
lint:
    cargo clippy -- -D warnings
    cargo fmt --check

format:
    cargo fmt

test *args:
    cargo nextest run "$@"

dev:
    bacon run

build:
    cargo build --release

clean:
    cargo clean
```

**Go:**
```just
lint:
    golangci-lint run
    test -z "$(gofmt -s -l .)"

format:
    gofmt -s -w .
    goimports -w .

test *args:
    go test ./... "$@"

dev:
    air

build:
    go build -o bin/{{PROJECT_NAME}} ./cmd/{{PROJECT_NAME}}

clean:
    rm -rf bin dist
```

## Detection Logic

**Service detection (start/stop needed):**
- Has `compose.yaml` or `docker-compose.yml` -> Docker Compose service
- Has `Dockerfile` + HTTP server code -> Container service
- Has `src/server.*` or `src/main.*` -> Application service

**Dev mode detection:**
- Python: Has FastAPI/Flask/Django -> uvicorn/flask/manage.py with reload
- Node: Has `dev` script in package.json
- Rust: Has `bacon.toml`; otherwise `bacon run` works without one (cargo-watch is archived)
- Go: Has `.air.toml`

## Migration from Makefile

If a Makefile exists but no Justfile:
1. Detect project type from Makefile commands
2. Suggest creating Justfile with equivalent recipes
3. Optionally keep Makefile for backwards compatibility
