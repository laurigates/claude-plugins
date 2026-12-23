# clippy-advanced - Reference

Detailed reference material for advanced Clippy configuration, CI integration, and patterns.

## Full clippy.toml Configuration

```toml
# clippy.toml - Project-wide clippy configuration

# An unknown key or a wrong value type is an error: clippy then checks nothing.
# Lint levels ("warn", "deny") do not belong here; set them in Cargo.toml.

# Restrict missing_docs_in_private_items to crate-visible items
missing-docs-in-crate-items = true

# Cognitive complexity threshold
# Functions with complexity above this will trigger a warning
cognitive-complexity-threshold = 15

# Type complexity threshold
# Complex types will trigger a warning
type-complexity-threshold = 100

# Function length threshold
# Long functions will trigger a warning
too-many-lines-threshold = 100

# Too many arguments threshold
too-many-arguments-threshold = 5

# Vec box size threshold
# Large heap allocations in Vec will trigger a warning
vec-box-size-threshold = 4096

# Disallowed methods with custom messages
disallowed-methods = [
  { path = "std::env::var", reason = "Use std::env::var_os for better Unicode handling" },
  { path = "std::panic::catch_unwind", reason = "Prefer structured error handling" },
  { path = "std::process::exit", reason = "Use Result propagation instead" },
]

# Disallowed types
disallowed-types = [
  { path = "std::collections::HashMap", reason = "Use indexmap::IndexMap for deterministic iteration" },
  { path = "once_cell::sync::Lazy", reason = "Use std::sync::LazyLock (Rust 1.80+)" },
]

# Allowed identifiers (bypass naming lints)
allowed-idents-below-min-chars = ["i", "j", "x", "y", "id", "db"]

# Array size threshold for performance lints
# Large arrays passed by value will trigger a warning
array-size-threshold = 512

# Scripts allowed in identifiers (disallowed_script_idents)
allowed-scripts = ["Latin", "Greek"]

# Blacklist/whitelist naming
# Use inclusive terminology
disallowed-names = ["foo", "bar", "baz", "master", "slave", "whitelist", "blacklist"]
```

## Full Cargo.toml Lint Configuration

```toml
# Cargo.toml - Modern workspace lint configuration (Rust 1.74+)
[workspace.lints.clippy]
# Default-on groups (correctness, complexity, perf, style, suspicious) need no
# entry. Give any group you do set priority = -1, so single lints override it.

# Complexity
cognitive_complexity = "warn"
too_many_arguments = "warn"
too_many_lines = "warn"
type_complexity = "warn"

# Performance
large_enum_variant = "warn"
large_stack_arrays = "warn"

# Documentation
missing_docs_in_private_items = "warn"

# Pedantic (selective)
pedantic = { level = "warn", priority = -1 }
must_use_candidate = "allow"
missing_errors_doc = "allow"
missing_panics_doc = "allow"
module_name_repetitions = "allow"

# Restriction (opt-in)
clone_on_ref_ptr = "warn"
dbg_macro = "warn"
empty_drop = "warn"
exit = "warn"
expect_used = "warn"
filetype_is_file = "warn"
get_unwrap = "warn"
panic = "warn"
print_stderr = "warn"
print_stdout = "warn"
todo = "warn"
unimplemented = "warn"
unreachable = "warn"
unwrap_used = "warn"

# Nursery (experimental, may have false positives)
use_self = "warn"
useless_let_if_seq = "warn"

# Cargo
cargo = { level = "warn", priority = -1 }
multiple_crate_versions = "warn"

[workspace.lints.rust]
# Rust lints
missing_docs = "warn"
unsafe_code = "warn"
```

## Allow and Deny Attributes

### Function-level Overrides

```rust
// Allow specific lint for entire function
#[allow(clippy::too_many_arguments)]
fn complex_function(a: i32, b: i32, c: i32, d: i32, e: i32, f: i32) {
    // ...
}

// Deny specific lint
#[deny(clippy::unwrap_used)]
fn critical_function() -> Result<(), Error> {
    // This will error if unwrap() is used
    Ok(())
}

// Warn for specific lint
#[warn(clippy::print_stdout)]
fn debug_function() {
    println!("This will warn");
}
```

### Module-level Configuration

```rust
// src/lib.rs or src/main.rs
#![warn(clippy::all)]
#![warn(clippy::pedantic)]
#![warn(clippy::nursery)]
#![deny(clippy::unwrap_used)]
#![deny(clippy::expect_used)]

// Allow specific lints
#![allow(clippy::module_name_repetitions)]
#![allow(clippy::must_use_candidate)]

// Individual module configuration
#[allow(clippy::pedantic)]
mod legacy_code {
    // Disable pedantic for this module
}
```

### Inline Suppression

```rust
// Suppress for specific line
#[allow(clippy::cast_possible_truncation)]
let x = value as u8;

// Suppress for expression
let y = {
    #[allow(clippy::cast_sign_loss)]
    negative_value as u32
};

// Suppress for block
{
    #![allow(clippy::indexing_slicing)]
    let element = slice[index];
}
```

## CI Integration

### Pin the toolchain

`dtolnay/rust-toolchain@stable` installs whatever stable is current when the job
runs, so each Rust release's new clippy lints fail `-D warnings` on `main` with
no PR in between. Pinning the action to a SHA does not change that: its
`toolchain` input still defaults to `stable`. Commit a `rust-toolchain.toml` at
the repository root instead:

```toml
[toolchain]
channel = "1.99.1"  # an exact release, not "stable"; Renovate bumps it
components = ["clippy", "rustfmt"]
```

- **Renovate bumps it.** Its built-in `rust-toolchain` manager reads this file
  and opens a PR per release, so a new lint fails on that PR instead of on
  `main`. When the repo groups updates (`group:allNonMajor`), give the toolchain
  its own group with this `packageRules` entry. Without the `groupSlug` the bump
  stays on the shared non-major branch, and a red toolchain PR blocks every
  other update in that group.

  ```json
  { "matchManagers": ["rust-toolchain"], "groupName": "rust toolchain", "groupSlug": "rust-toolchain" }
  ```

- **Root, not a crate directory.** rustup looks for the file in the working
  directory and its parents. A copy under `src-tauri/` or `server/` leaves steps
  that run from the root (`rustup target add`, release jobs) on a different
  toolchain.
- **Install it in CI with `rustup toolchain install --no-self-update`.** With no
  toolchain argument (rustup 1.28+, which GitHub-hosted runners carry) it
  installs the toolchain the file names, with its `components`. Add per-job
  extras from the repo directory (`rustup component add llvm-tools-preview`,
  `rustup target add <triple>`); they land on the pinned toolchain.
- **`dtolnay/rust-toolchain`'s `components:` input installs onto `stable`**, not
  onto the pinned toolchain, so `cargo` never sees those components. A job that
  keeps the action still builds with the pinned toolchain, because the file
  overrides the `rustup default` the action sets, but it pays for an unused
  stable install.

### GitHub Actions - Strict Linting

```yaml
name: Clippy

on: [push, pull_request]

env:
  CARGO_TERM_COLOR: always

jobs:
  clippy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - name: Install the pinned toolchain
        run: rustup toolchain install --no-self-update

      - uses: Swatinem/rust-cache@v2.9.3

      - name: Run clippy
        run: |
          cargo clippy --workspace --all-targets --all-features -- -D warnings

      - name: Run clippy pedantic
        run: |
          cargo clippy --workspace --all-targets --all-features -- \
            -W clippy::pedantic \
            -W clippy::nursery \
            -D clippy::correctness
```

### GitHub Actions - Reviewdog Integration

```yaml
name: Clippy Review

on: [pull_request]

jobs:
  clippy-review:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - name: Install the pinned toolchain
        run: rustup toolchain install --no-self-update

      - uses: Swatinem/rust-cache@v2.9.3

      - uses: giraffate/clippy-action@v1.0.1
        with:
          reporter: 'github-pr-review'
          github_token: ${{ secrets.GITHUB_TOKEN }}
          clippy_flags: --all-targets --all-features
```

### Pre-commit Hook

```yaml
# .pre-commit-config.yaml
repos:
  - repo: local
    hooks:
      - id: cargo-clippy
        name: cargo clippy
        entry: cargo clippy
        args: ['--all-targets', '--all-features', '--', '-D', 'warnings']
        language: system
        pass_filenames: false
        files: \.rs$
```

## rust-analyzer Integration

Configure in VS Code settings or rust-analyzer config:

```json
// .vscode/settings.json
{
  "rust-analyzer.check.command": "clippy",
  "rust-analyzer.check.extraArgs": [
    "--all-targets",
    "--all-features",
    "--",
    "-W",
    "clippy::pedantic",
    "-W",
    "clippy::nursery"
  ],
  "rust-analyzer.checkOnSave": true
}
```

Or in `rust-analyzer.toml`:

```toml
# rust-analyzer.toml
[check]
command = "clippy"
extraArgs = [
  "--all-targets",
  "--all-features",
  "--",
  "-W", "clippy::pedantic",
  "-W", "clippy::nursery",
  "-A", "clippy::module_name_repetitions"
]
```

## Disallowed Methods Configuration

```toml
# clippy.toml
disallowed-methods = [
  # Prevent unwrap/expect in production code
  { path = "std::option::Option::unwrap", reason = "Use unwrap_or, unwrap_or_else, or proper error handling" },
  { path = "std::result::Result::unwrap", reason = "Use unwrap_or, unwrap_or_else, or the ? operator" },
  { path = "std::option::Option::expect", reason = "Use unwrap_or, unwrap_or_else, or proper error handling" },
  { path = "std::result::Result::expect", reason = "Use unwrap_or, unwrap_or_else, or the ? operator" },

  # Prevent process::exit
  { path = "std::process::exit", reason = "Return from main or propagate errors" },

  # Environment variable handling
  { path = "std::env::var", reason = "Use std::env::var_os for better Unicode handling" },

  # Functions, not types
  { path = "std::sync::mpsc::channel", reason = "Use crossbeam-channel for better performance" },
  { path = "std::mem::uninitialized", reason = "Use MaybeUninit instead" },
]

# Macros have their own key; under disallowed-methods they only warn
# "expected a function, found a macro" and are not checked
disallowed-macros = [
  { path = "std::panic", reason = "Use Result and proper error handling" },
  { path = "std::println", reason = "Use logging (log, tracing) instead of println" },
  { path = "std::eprintln", reason = "Use logging (log, tracing) instead of eprintln" },
]

disallowed-types = [
  # Prefer newer stdlib types
  { path = "std::collections::HashMap", reason = "Consider indexmap for deterministic ordering" },
]
```

## Advanced Patterns

### Conditional Linting for Tests

```rust
// src/lib.rs
#![deny(clippy::unwrap_used)]

// tests/integration.rs
#![allow(clippy::unwrap_used)]  // Ok in tests

#[cfg(test)]
mod tests {
    // Tests can use unwrap
    #[test]
    fn test_something() {
        let value = Some(42);
        assert_eq!(value.unwrap(), 42);
    }
}
```

### Feature-gated Lints

```rust
#![cfg_attr(not(feature = "unsafe_optimizations"), deny(unsafe_code))]
#![cfg_attr(feature = "unsafe_optimizations", warn(unsafe_code))]
```

### Documentation Lints

```rust
// Enforce documentation
#![warn(missing_docs)]
#![warn(clippy::missing_docs_in_private_items)]

/// Public function documentation
pub fn public_function() {
    // ...
}

/// Private function documentation (if pedantic enabled)
fn private_function() {
    // ...
}
```

## Best Practices

1. **Start with defaults, gradually enable stricter lints**:
   ```toml
   [workspace.lints.clippy]
   pedantic = { level = "warn", priority = -1 }
   ```

2. **Use Cargo.toml for workspace-wide configuration**:
   ```toml
   [workspace.lints.clippy]
   # Applies to a member crate only if it sets `[lints] workspace = true`
   ```

3. **Document why lints are suppressed**:
   ```rust
   #[allow(clippy::cast_possible_truncation)]  // Value range validated above
   let x = value as u8;
   ```

4. **Treat warnings as errors in CI**:
   ```yaml
   - run: cargo clippy -- -D warnings
   ```

5. **Enable pedantic selectively**:
   ```toml
   pedantic = { level = "warn", priority = -1 }
   must_use_candidate = "allow"  # Too noisy
   ```

6. **Use disallowed-methods for project-specific rules**:
   ```toml
   disallowed-macros = [
     { path = "std::println", reason = "Use tracing instead" }
   ]
   ```

7. **Integrate with rust-analyzer** for real-time feedback

8. **Review and update configuration** as project matures

## Troubleshooting

**Too many warnings:**
```bash
# Start with just correctness
cargo clippy -- -A clippy::all -D clippy::correctness
# Then drop the -A, and enable more groups
```

**False positives:**
```rust
#[allow(clippy::specific_lint)]  // Document why
fn special_case() { }
```

**Lint not applying:** check that the crate has `[lints] workspace = true`.
```bash
# Check clippy version
cargo clippy --version
# Update toolchain
rustup update
```

**CI failures due to new lints:** the job installs a floating `stable`. Pin
the compiler in a root `rust-toolchain.toml` so new lints arrive as a Renovate
PR; see [Pin the toolchain](#pin-the-toolchain).
