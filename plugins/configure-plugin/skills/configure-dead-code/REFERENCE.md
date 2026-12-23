# Dead Code Detection Reference

Configuration templates and usage examples for dead code detection tools.

## Knip Configuration (JavaScript/TypeScript)

### Install Knip

```bash
npm install --save-dev knip
# or
bun add --dev knip
```

### `knip.json` Template

Knip finds entry points from `package.json` and from the config files of the tools
it knows (Vitest, Vite, Next.js, ESLint, …), and skips what `.gitignore` lists.
Run `npx knip` without a config first. List only what it could not find:

```json
{
  "$schema": "https://unpkg.com/knip@6/schema.json",
  "entry": ["src/cli.ts", "scripts/*.ts"],
  "project": ["src/**/*.{ts,tsx}", "scripts/**/*.ts"]
}
```

- Do not put tests in `ignore`: `ignore` hides findings in a file, it does not
  exclude the file from the analysis. For code that only tests use, run `--production`.
- `ignoreDependencies` and `ignoreBinaries` are for confirmed false positives, by name.
- A monorepo sets `entry` and `project` per workspace, under `workspaces`.
- `ignoreExportsUsedInFile: true` drops exports that are also used in their own file.

Knip prints configuration hints for redundant or unused patterns. Remove those lines.

The same in TypeScript, as `knip.config.ts`:

```typescript
import type { KnipConfig } from 'knip';

export default {
  entry: ['src/cli.ts', 'scripts/*.ts'],
  project: ['src/**/*.{ts,tsx}', 'scripts/**/*.ts'],
} satisfies KnipConfig;
```

### Package.json Scripts

```json
{
  "scripts": {
    "knip": "knip",
    "knip:production": "knip --production",
    "knip:dependencies": "knip --dependencies",
    "knip:exports": "knip --exports",
    "knip:files": "knip --files"
  }
}
```

### Knip Usage

```bash
# Find all unused code
npm run knip

# Production mode: leaves out tests and devDependencies
npm run knip:production

# Find unused dependencies only
npm run knip:dependencies

# Find unused exports only
npm run knip:exports

# Remove unused exports and dependencies (edits source files and package.json)
npx knip --fix

# Also delete unused files
npx knip --fix --allow-remove-files
```

## Vulture Configuration (Python)

### Install Vulture

```bash
uv add --group dev vulture
```

### `pyproject.toml` Section

```toml
[tool.vulture]
paths = ["src", "vulture_allowlist.py"]
min_confidence = 60
exclude = ["*/migrations/*"]
ignore_decorators = ["@app.route", "@celery.task"]
ignore_names = ["setUp", "tearDown", "visit_*"]
```

Unused functions, classes, methods and variables are always reported at 60%, so
`min_confidence = 80` leaves only imports, arguments and unreachable code. Do not
set `make_whitelist` here: every run would print a whitelist in place of the report.

### Allowlist File (`vulture_allowlist.py`)

Vulture counts a name as used when the file **mentions** it. Defining the name
there does not help; the definition is reported too.

```python
# Library API, used by callers outside this repository
public_api_function
_.on_disconnect  # a method: called by the framework
```

### Vulture Usage

```bash
# Scan the configured paths
uv run vulture

# Generate an allowlist, then delete every line that is really dead code
uv run vulture src/ --make-whitelist > vulture_allowlist.py

# Largest findings first
uv run vulture src/ --sort-by-size
```

Exit code 3 means that dead code was found.

## deadcode Configuration (Python Alternative)

### Install deadcode

```bash
uv add --group dev deadcode
```

### `pyproject.toml` Section

```toml
[tool.deadcode]
exclude = [
    "tests",
    "migrations",
]
ignore-names = [
    "Meta",
    "setUp",
    "tearDown",
]
```

### Run deadcode

```bash
uv run deadcode src/
```

## cargo-machete Configuration (Rust)

### Install cargo-machete

```bash
cargo install cargo-machete --locked
```

### False Positives (`Cargo.toml`)

The only configuration is package metadata; there is no `.cargo-machete.toml`.

```toml
[package.metadata.cargo-machete]   # [workspace.metadata.cargo-machete] in the workspace root
ignored = ["prost"]                # used only in code that build.rs generates
```

### cargo-machete Usage

```bash
# Find unused dependencies, in all crates below the current directory
cargo machete

# Fewer false positives (runs cargo metadata, may update Cargo.lock)
cargo machete --with-metadata

# Fix automatically
cargo machete --fix

# One crate: give its directory
cargo machete crates/my-crate
```

## CI/CD Integration

### GitHub Actions - Knip

```yaml
- name: Install dependencies
  run: npm ci

- name: Run Knip
  run: npm run knip
  continue-on-error: true  # Don't fail CI, just warn

- name: Run Knip (production mode)
  run: npm run knip:production
  continue-on-error: true
```

### GitHub Actions - Vulture

```yaml
- name: Install dependencies
  run: uv sync --group dev

- name: Run Vulture
  run: uv run vulture
  continue-on-error: true  # Don't fail CI, just warn
```

### GitHub Actions - cargo-machete

```yaml
- name: Install cargo-machete
  uses: taiki-e/install-action@cargo-machete

- name: Check for unused dependencies
  run: cargo machete
  continue-on-error: true  # Don't fail CI, just warn
```

## Pre-commit Integration

### Knip (warning only)

```yaml
repos:
  - repo: local
    hooks:
      - id: knip
        name: knip
        entry: npx knip
        language: system # use the project's node_modules
        pass_filenames: false
        always_run: true
        stages: [manual]  # Only run manually, not on every commit
```

### Vulture (warning only)

```yaml
repos:
  - repo: local
    hooks:
      - id: vulture
        name: vulture
        entry: uv run vulture
        language: system
        types: [python]
        pass_filenames: false
        stages: [manual]  # Only run manually
```
