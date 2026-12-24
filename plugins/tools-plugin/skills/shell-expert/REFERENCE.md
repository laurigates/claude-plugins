# Shell Expert - Detailed Reference

## Command-Line Tools Reference

### jq - JSON Query and Transformation

```bash
# Pretty-print JSON
jq . data.json

# Extract specific value
jq -r '.key.subkey' data.json

# Filter arrays
jq '.items[] | select(.status == "active")' data.json

# Transform structure
jq '{name: .fullName, age: .years}' data.json

# Multiple filters
jq '.items[] | select(.status == "active") | {name, id}' data.json

# Array operations
jq '[.items[] | .price] | add' data.json  # Sum prices
jq '.items | length' data.json            # Count items
jq '.items | sort_by(.name)' data.json    # Sort array
```

### yq - YAML Query and Edit

```bash
# Read value
yq '.services.web.image' docker-compose.yml

# Update in-place
yq -i '.version = "2.1.0"' config.yml

# Convert YAML to JSON
yq -o json config.yml

# Convert JSON to YAML
yq -P config.json

# Merge YAML files
yq eval-all 'select(fileIndex == 0) * select(fileIndex == 1)' base.yml override.yml

# Delete key
yq -i 'del(.obsolete.key)' config.yml

# Add array element
yq -i '.items += ["new-item"]' config.yml
```

### jd - JSON Diff and Patch

```bash
# Show differences
jd v1.json v2.json

# Create patch file
jd -set v1.json v2.json > patch.json

# Apply patch
jd -p patch.json v1.json

# Output formats
jd -f patch v1.json v2.json  # Patch format
jd -f merge v1.json v2.json  # Merge format
```

### fd - Modern Find Alternative

```bash
# Find by pattern
fd 'ReportGenerator'

# Find by extension
fd -e md
fd -e 'js' -e 'ts'  # Multiple extensions

# Exclude a directory
fd -t f -e sh -E vendor

# Find with size constraints
fd --size +1M       # Larger than 1MB
fd --size -10k      # Smaller than 10KB

# Find by type
fd -t f             # Files only
fd -t d             # Directories only
fd -t l             # Symlinks only

# Exclude patterns
fd -E 'node_modules' -E '.git'

# Case-insensitive
fd -i readme
```

### rg (ripgrep) - Fast Recursive Grep

```bash
# Basic search
rg 'DATABASE_URL'

# Search specific file types
rg 'TODO' -t python
rg 'import' -t js -t ts

# Search with context
rg -C 3 'error'      # 3 lines before and after
rg -A 2 'error'      # 2 lines after
rg -B 2 'error'      # 2 lines before

# Search and replace preview
rg 'old_name' --replace 'new_name'

# Case-insensitive
rg -i 'error'

# Whole word match
rg -w 'test'

# Show files without matches
rg --files-without-match 'pattern'

# Count matches
rg -c 'pattern'

# Only show filenames
rg -l 'pattern'

# Ignore git and hidden files
rg --no-ignore --hidden 'pattern'
```

### lsd - Modern ls

```bash
# List with icons and details
lsd -l

# Tree view
lsd --tree
lsd --tree --depth 2

# Sort by time
lsd -lt

# Sort by size
lsd -lS

# Show file permissions octal
lsd -l --permission octal

# Human-readable sizes
lsd -lh

# Show all files including hidden
lsd -la
```

### mermaid-cli - Diagrams as Code

```bash
# Generate SVG from Mermaid definition
mmdc -i flow.mmd -o flow.svg

# Generate PNG with custom theme
mmdc -i diagram.mmd -o diagram.png -t dark

# Generate PDF
mmdc -i chart.mmd -o chart.pdf

# Set background color
mmdc -i diagram.mmd -o diagram.png -b transparent

# Set size (longer side; mermaid-cli v12+)
mmdc -i diagram.mmd -o diagram.png --size 1920
```

## Advanced Automation Examples

### Parallel Execution Pattern

```bash
# Using GNU parallel
find . -name "*.log" | parallel -j+0 gzip {}

# Using xargs
find . -name "*.txt" -print0 | xargs -0 -P 4 -I {} process_file {}

# Background jobs with wait
for file in *.data; do
    process_heavy "$file" &
    # Limit concurrent jobs
    while (( $(jobs -r | wc -l) >= 4 )); do
        sleep 0.1
    done
done
wait # Wait for all remaining jobs

# Parallel with progress
parallel --bar -j4 process_file ::: *.txt
```

### Cross-Platform Detection

```bash
detect_distro() {
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        DISTRO="$ID"
        DISTRO_VERSION="$VERSION_ID"
    fi
}

detect_architecture() {
    case "$(uname -m)" in
        x86_64)  ARCH="amd64" ;;
        aarch64) ARCH="arm64" ;;   # Linux
        arm64)   ARCH="arm64" ;;   # macOS
        armv7l)  ARCH="armv7" ;;
        *)       ARCH="unknown" ;;
    esac
}

check_command() {
    command -v "$1" >/dev/null 2>&1
}
```

### Argument Parsing

```bash
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -v|--verbose)
                VERBOSE=1
                shift
                ;;
            -o|--output)
                OUTPUT_FILE="$2"
                shift 2
                ;;
            --)
                shift
                break
                ;;
            -*)
                echo "Unknown option: $1" >&2
                exit 1
                ;;
            *)
                POSITIONAL_ARGS+=("$1")
                shift
                ;;
        esac
    done
}
```

### File Locking

```bash
# Using flock (util-linux; macOS does not ship it)
(
    flock -x 200  # Exclusive lock
    # Critical section
    echo "Processing..."
) 200>"${TMPDIR:-/tmp}/myapp.lock"

# Using mkdir (atomic operation, works everywhere)
lock_dir="${TMPDIR:-/tmp}/myapp.lock.d"
if mkdir "$lock_dir" 2>/dev/null; then
    trap 'rmdir "$lock_dir"' EXIT
    # Critical section
else
    echo "Another instance is running" >&2
    exit 1
fi
```

### Retry Logic

```bash
retry() {
    local max_attempts="$1"
    local delay="$2"
    local attempt=1
    shift 2

    # "$@" keeps each argument intact; a command held in a string is re-split
    until "$@"; do
        if (( attempt >= max_attempts )); then
            echo "Command failed after $max_attempts attempts" >&2
            return 1
        fi
        echo "Attempt $attempt failed. Retrying in ${delay}s..." >&2
        sleep "$delay"
        attempt=$((attempt + 1))
    done
}

# Usage
retry 3 5 curl -f https://example.com/api
```

### Logging Functions

```bash
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*" >&2
}

log_info() {
    log "INFO: $*"
}

log_error() {
    log "ERROR: $*"
}

log_debug() {
    # `if`, not `[[ … ]] &&`: that returns 1 when DEBUG is unset and ends a set -e script
    if [[ -n "${DEBUG:-}" ]]; then log "DEBUG: $*"; fi
}
```

### Configuration File Parsing

```bash
# Parse simple KEY=VALUE config
parse_config() {
    local config_file="$1" key value
    # `|| [[ -n "$key" ]]` keeps a last line that has no newline
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        # Skip comments and empty lines
        [[ "$key" =~ ^[[:space:]]*# ]] && continue
        [[ -z "$key" ]] && continue

        # Trim surrounding whitespace, then one pair of double quotes.
        # Not `echo "$value" | xargs`: that fails on an apostrophe and eats backslashes
        key="${key#"${key%%[![:space:]]*}"}";     key="${key%"${key##*[![:space:]]}"}"
        value="${value#"${value%%[![:space:]]*}"}"; value="${value%"${value##*[![:space:]]}"}"
        [[ "$value" == \"*\" ]] && value="${value:1:${#value}-2}"

        # Export as environment variable
        export "$key"="$value"
    done < "$config_file"
}
```

## Troubleshooting Guide

### Common Issues and Solutions

**Spaces in filenames**
```bash
# Wrong
for file in $(find . -name "*.txt"); do
    process "$file"  # Breaks on spaces
done

# Right
find . -name "*.txt" -print0 | while IFS= read -r -d '' file; do
    process "$file"
done

# Or use array
while IFS= read -r -d '' file; do
    files+=("$file")
done < <(find . -name "*.txt" -print0)

for file in "${files[@]}"; do
    process "$file"
done
```

**Pipe failures**
```bash
# Without pipefail
false | true
echo $?  # Returns 0

# With pipefail
set -o pipefail
false | true
echo $?  # Returns 1
```

**Race conditions**
```bash
# Wrong - race condition
if [[ ! -f "$file" ]]; then
    touch "$file"
fi

# Right - atomic operation
set -o noclobber
echo "data" > "$file" || {
    echo "File already exists" >&2
    exit 1
}
```

**Signal handling**
```bash
cleanup() {
    local exit_code=$?
    # Cleanup resources
    [[ -z "${TEMP_FILE:-}" ]] || rm -f "$TEMP_FILE"
    [[ -z "${CHILD_PID:-}" ]] || kill "$CHILD_PID" 2>/dev/null || true
    exit "$exit_code"
}

trap cleanup EXIT
trap 'echo "Interrupted" >&2; exit 130' INT
trap 'echo "Terminated" >&2; exit 143' TERM
```

**Performance issues**
```bash
# Wrong - slow
for file in *.log; do
    count=$(grep -c "ERROR" "$file")
    echo "$file: $count"
done

# Right - faster
grep -c "ERROR" *.log

# Profile with time
time {
    # Commands to profile
}

# Profile with strace
strace -f -c bash script.sh   # -f follows the commands the script starts
```

**Portability problems**
```bash
# Test POSIX compliance
dash script.sh
ash script.sh

# Check for bash-specific features
shellcheck --shell=sh script.sh

# Portable shebang
#!/usr/bin/env bash

# Check for required commands
for cmd in jq curl; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: $cmd is required but not installed" >&2
        exit 1
    fi
done
```

### `pipefail` and readers that exit early

`grep -q` exits as soon as it matches, and `head -N` exits after N lines. Either
closes its end of the pipe. A producer that is still writing then gets `SIGPIPE`
(exit 141) or a write error ("Broken pipe", exit 1 for a builtin like `printf`).
Without `pipefail` the pipeline takes the last command's status, so nothing
happens. With `pipefail` it takes the producer's failure, so a `grep -q` that
**matched** reports failure and sends control down the `||` or `else` branch.

Whether the producer finishes first depends on timing: output size, the pipe
buffer, and scheduling. The same test can pass every time on macOS and fail on a
Linux CI runner.

```bash
set -euo pipefail

# Wrong: intermittently false-negative
printf '%s\n' "$section" | grep -Fq "$needle" || fail "not documented"
some_command | grep -q "ready" || fail "not ready"
exists() { gh label list --json name --jq '.[].name' | grep -Fxq "$1"; }

# Right: no second process, so nothing can take SIGPIPE
grep -Fq "$needle" <<<"$section" || fail "not documented"

# Right: capture into a variable first, then read it with a here-string
output=$(some_command)
grep -q "ready" <<<"$output" || fail "not ready"

# Right, inside a function: check the capture's status explicitly, because
# `if exists ...` suspends set -e for the whole function body
exists() {
  local names
  names=$(gh label list --json name --jq '.[].name') || { echo "label lookup failed" >&2; exit 1; }
  grep -Fxq "$1" <<<"$names"
}

# Right: grep without -q reads to EOF, so the producer always finishes
some_command | grep "ready" >/dev/null || fail "not ready"
```

Capture with an assignment, not inline. `grep -q PAT <<<"$(some_command)"`
also avoids `SIGPIPE`, but it loses the producer's exit status: if
`some_command` fails, grep sees empty or partial input and reports a miss. In a
membership test that decides whether to create, rename or delete something, a
failed lookup then reads as "absent". The assignment `output=$(some_command)`
returns the command's status, so at top level `set -e` stops the script there.

That stop only happens where errexit is active. Bash suspends `set -e` inside
a function called from `if`, `while`, `until`, `!`, or the left side of `&&` or
`||`, so a failed capture in `exists()` falls through to the grep and still
reads as "absent". Check the status on the assignment itself, as the
`exists()` example in this section does, and declare the variable with `local` on its own line:
`local names=$(cmd)` returns the status of `local`, which is 0. Capture inside
the function rather than once at the top of the script: a script that creates,
renames or deletes the things it tests for would otherwise test against a list
that is out of date after its first change.

`| head` has the same mechanism. It is usually deliberate truncation, so drop
`pipefail` for that script or add `|| true` to that line. Do not add `|| true`
to a `grep -q` check, because it would hide a real miss as well.

**GitHub Actions `run:` steps.** Only an explicit `shell: bash` runs with
`pipefail`, as `bash --noprofile --norc -eo pipefail {0}`. That can be set on the
step, in job `defaults.run.shell`, or in workflow `defaults.run.shell`. A step
with no `shell:` runs `bash -e {0}`, which has no `pipefail`
([workflow syntax, `jobs.<job_id>.steps[*].shell`](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax)).
Adding `shell: bash` to an existing step can therefore turn a working
`| grep -q` into an intermittent failure.

**Enforce it mechanically.** A scan that flags `| grep -q`/`--quiet`/`--silent`
in files that set `pipefail`, and in workflow steps whose effective shell is
`bash`, catches the pattern before it flakes. ForumViriumHelsinki/.github
`.github/tests/pipefail-grep-q/run.sh` is a worked example.

## Performance Optimization Tips

1. **Avoid unnecessary subshells**: Use `${var//search/replace}` instead of `$(echo "$var" | sed 's/search/replace/')`
2. **Use built-in commands**: Prefer `[[ ]]` over `[ ]`, use `${#var}` instead of `$(echo "$var" | wc -c)`
3. **Minimize external commands**: Use bash built-ins when possible
4. **Batch operations**: Process multiple files at once instead of one by one
5. **Use parallel processing**: Leverage multiple cores with parallel or xargs -P
6. **Profile before optimizing**: Use `time` and `strace` to identify bottlenecks
