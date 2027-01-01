---
created: 2026-01-18
modified: 2027-01-01
reviewed: 2027-01-01
requires: bash 5+
paths:
  - "**/*.sh"
  - "scripts/**"
---

# Shell Scripting Patterns

Safe, portable shell scripting patterns for use in skills and commands.

## Reserved Variable Names

These variables are read-only or have special meaning in bash/zsh. Use prefixed alternatives instead.

| Reserved | Shell | Reason | Use Instead |
|----------|-------|--------|-------------|
| `status` | zsh | Read-only exit status | `item_status`, `doc_status` |
| `name` | both | Common collision | `item_name`, `file_name` |
| `type` | both | Common collision | `item_type`, `doc_type` |
| `path` | zsh | Tied to `PATH`: assigning it breaks command lookup | `file_path`, `doc_path` |
| `PWD` | both | Overwritten by every `cd` | - |
| `OLDPWD` | both | Overwritten by every `cd` | - |
| `UID` | both | Read-only user ID | - |
| `EUID` | both | Read-only effective user ID | - |
| `PPID` | both | Read-only parent process ID | - |
| `RANDOM` | both | Special, generates random numbers | - |
| `SECONDS` | both | Special, time since shell start | - |
| `LINENO` | both | Special, current line number | - |
| `HISTCMD` | both | Read-only history number | - |
| `HOSTNAME` | both | May be read-only | - |
| `HOSTTYPE` | both | May be read-only | - |
| `OSTYPE` | both | May be read-only | - |

**Convention**: Prefix variables with descriptive context (e.g., `prp_`, `adr_`, `doc_`).

## YAML Frontmatter Extraction

### Standard Pattern

Use this consistent pattern for extracting YAML frontmatter fields:

```bash
# Safe frontmatter field extraction
# Pattern: grep for field at start of line, extract value, trim whitespace
extract_field() {
  local file="$1"
  local field="$2"
  head -50 "$file" | grep -m1 "^${field}:" | sed 's/^[^:]*:[[:space:]]*//' | tr -d '\r'
}

# Usage
doc_status=$(extract_field "$file" "status")
confidence=$(extract_field "$file" "confidence")
```

### Inline Extraction (for loops)

```bash
# Safe inline extraction - prefix all variables
for prp in docs/prps/*.md; do
  prp_name=$(basename "$prp")
  prp_status=$(head -50 "$prp" | grep -m1 "^status:" | sed 's/^[^:]*:[[:space:]]*//')
  prp_confidence=$(head -50 "$prp" | grep -m1 "^confidence:" | sed 's/^[^:]*:[[:space:]]*//')
  echo "$prp_name | $prp_status | $prp_confidence"
done
```

### Key Patterns

| Purpose | Pattern |
|---------|---------|
| First match only | `grep -m1` |
| Case-insensitive | `grep -im1` |
| Anchor to line start | `^fieldname:` |
| Extract value after colon | `sed 's/^[^:]*:[[:space:]]*//'` |
| Limit to frontmatter | `head -50` (generous) or `head -20` (strict) |
| Remove carriage returns | `tr -d '\r'` |

### Multi-Value Fields (Arrays)

For YAML arrays like `related:`, extract and parse separately:

```bash
# Extract array items (assumes - prefix format)
get_array_field() {
  local file="$1"
  local field="$2"
  awk -v field="$field" '
    /^---$/ { in_front = !in_front; next }
    in_front && $0 ~ "^"field":" { capture = 1; next }
    capture && /^[[:space:]]*-/ { gsub(/^[[:space:]]*-[[:space:]]*/, ""); print }
    capture && /^[a-z]/ { exit }
  ' "$file"
}

# Usage
related_items=$(get_array_field "$file" "related")
```

## Hook Script Conventions

### Error Handling Flags

All hook scripts must include `set -euo pipefail` after the shebang and comment block. Exception: logging/observability hooks may use `set -uo pipefail` (omit `-e`) with a comment explaining why.

#### `pipefail` + `producer | head` aborts on SIGPIPE (exit 141)

A multi-section diagnostic/collector script (each section runs a check, emits a
result, and the script must reach the *next* section regardless) should use
`set -u` alone — **not** `set -euo pipefail`. Under `pipefail`, any
`producer | head -N` pipeline where `head` closes the pipe early sends the
producer `SIGPIPE`; `pipefail` then reports the pipeline as exit **141**
(128 + 13), and `set -e` aborts the whole script mid-run. `ps -Aeo … | head -21`
is the canonical trigger — `ps` keeps writing after `head` has its 21 lines.

```bash
# Wrong for a run-every-section collector: first `| head` SIGPIPE kills the run
set -euo pipefail
top="$(ps -Aeo pid,pcpu,comm -r | head -21)"   # ps → SIGPIPE → pipefail 141 → abort

# Right: -u only; a single failing section can't abort the rest
set -u
top="$(ps -Aeo pid,pcpu,comm -r | head -21)"   # pipeline returns head's 0
```

This is distinct from hook scripts, which *should* fail fast — the rule is
**match the flags to the script's job**: fail-fast tools want `-e`; a diagnostic
that emits its own PASS/WARN/FAIL per section wants to run every section, so drop
`-e`/`pipefail` and guard only unset vars.

#### `pipefail` + `printf "$var" | grep -q` turns a hit into a miss

The same SIGPIPE, inverted: `grep -q` exits on its **first match**, so the
`printf`/`echo` feeding it gets a closed pipe on its next write, and `pipefail`
reports the pipeline as failed. The assertion reads a correct match as a miss,
intermittently (#2959: `printf: write error: Broken pipe`). Read the captured
value from a here-string, which has no writer process:

```bash
if printf '%s' "$out" | grep -qF "$rel"; then   # Wrong under pipefail: flaky
if grep -qF "$rel" <<<"$out"; then              # Right
```

`scripts/lint-shell-scripts.sh` Check 6 errors on the first form in any test
suite that enables `pipefail`: a `*.sh` directly inside a `tests/` directory
(`scripts/tests/`, `<plugin>/scripts/tests/`,
`<plugin>/skills/<skill>/scripts/tests/`, `experiments/<x>/tests/`) or a
`<plugin>/hooks/test-*.sh`. Non-test scripts are not linted for it, but take the
same fix: in a hook, the race turns a block into a silent pass.

#### `set -e` + `OUT=$(cmd-that-exits-nonzero)` aborts *before* the next line

Under `set -e` (which GitHub Actions applies to every `run:` block: `bash -e {0}`
by default, `bash --noprofile --norc -eo pipefail {0}` with an explicit
`shell: bash`), a command substitution whose command **exits non-zero**
fails the whole statement, so the script aborts **at the assignment**, before
any code that inspects `OUT`. A script deliberately designed to exit `1` as a
*signal* (an invalid-input parser, a validator that carries its verdict in
`STATUS=`/`VALID=` output) is the classic trap: the intended "read the output,
branch on it" step never runs.

```yaml
# Wrong (GitHub Actions run: — set -e): parser exits 1 on bad input,
# so the step aborts here; the `valid=` output and the reject branch never run.
- run: |
    OUT=$(bash validate.sh --in x)      # validate.sh exits 1 on invalid → step dies
    echo "valid=$(printf '%s\n' "$OUT" | grep -m1 '^VALID=' | cut -d= -f2)" >> "$GITHUB_OUTPUT"
- if: steps.x.outputs.valid != 'true'   # never reached
  run: echo "rejected"
```

```yaml
# Right: neutralize the exit so the verdict flows through the OUTPUT, not $?
- run: |
    OUT=$(bash validate.sh --in x) || true
    echo "valid=$(printf '%s\n' "$OUT" | grep -m1 '^VALID=' | cut -d= -f2)" >> "$GITHUB_OUTPUT"
```

Applies anywhere `set -e` is active (an Actions `run:`, a `set -euo pipefail`
script). Prefer a script whose exit code and its structured `STATUS=` output
agree *and* a caller that reads the output — capture with `|| true` when you
mean to branch on the content rather than abort on the exit. (Observed
2026-07-18: a workflow's "reject an invalid packet + comment" step was dead code
because `OUT=$(bash parser.sh)` aborted the step before the comment path.)

#### `git -C <dir>` under pre-commit answers for the calling repo

pre-commit exports `GIT_INDEX_FILE` (and a hook may export `GIT_DIR`), and git
honours those over `-C`. A guard or test that points git at a fixture or another
checkout (`git -C "$fixture" rev-parse`, `git -C "$dir" ls-files`) then reads the
repo being committed: the result is wrong and the run can be slow, while the same
script passes when run by hand. Unset the family at the top of any script that
runs git against a directory other than its own repo:

```bash
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
```

Reproduce it by exporting `GIT_DIR` and `GIT_INDEX_FILE` for the real repo
before running the script. (Observed 2026-12-01: `test-check-skill-fact-denylist.sh`
took minutes under pre-commit and scanned the real repo's paths in a fixture
directory; same class as the hook-test isolation in #1745.)

### Block Function

Hook scripts that block tool use (exit code 2) must use a standard `block()` function:

```bash
block() {
    echo "$1" >&2
    exit 2
}
```

Do not use variants like `block_error()`, `block_with_reminder()`, or inline `echo >&2; exit 2`.

### Variable Naming

Use `TOOL_NAME` (not `TOOL`) when extracting the tool name from hook input:

```bash
TOOL_NAME=$(echo "$INPUT" | jq -r '.tool_name // empty')
```

### Lint Script

Run `bash scripts/lint-shell-scripts.sh` to validate all scripts comply with these conventions. Use `--fix` to auto-fix shebang issues.

### Suppressing shellcheck findings

A **file-level** `# shellcheck disable=SCxxxx` directive must appear immediately after the shebang and **before the first command** — including before `set -uo pipefail`. Placed after any command, it degrades to a *next-statement* directive and silently scopes only the following line:

```bash
#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2002   # file-level: must precede the first command
set -uo pipefail
# ... rest of the script ...
```

```bash
#!/usr/bin/env bash
set -uo pipefail
# shellcheck disable=SC2015          # WRONG: now only scopes the next line
```

Two findings worth suppressing rather than rewriting in **test scripts** (where the idiom is deliberate): `SC2015` (`cmd && pass++ || fail` — the `++` is arithmetic that exits 0 here, so the `|| fail` branch only runs on real failure) and `SC2002` (piping a fixture through `cat` for readability). Prefer a justified file-level disable with a comment over churning every assertion.

**Meta-gotcha — pre-commit only shellchecks *staged* files.** Editing a script that "passed" before can surface pre-existing findings that were never actually checked (the hook never re-ran on that file since they were introduced). Don't assume an untouched-looking lint failure is something your edit caused; the whole file is being linted, possibly for the first time in a while. Run `shellcheck <file>` directly to see the full picture before committing.

## Error Handling

### Standard Fallback Pattern

```bash
# Always provide a fallback for missing fields
prp_status=$(head -50 "$prp" | grep -m1 "^status:" | sed 's/^[^:]*:[[:space:]]*//' || true)

# With default value
prp_status=${prp_status:-"unknown"}
```

### Silent Errors for Optional Fields

```bash
# Suppress errors for missing files or fields
confidence=$(head -50 "$prp" 2>/dev/null | grep -m1 "^confidence:" | sed 's/^[^:]*:[[:space:]]*//' || echo "")
```

### Check Before Use

```bash
# Validate required fields
if [ -z "$prp_status" ]; then
  echo "Warning: $prp_name missing status field"
  continue
fi
```

## File Iteration Patterns

### Safe Glob Iteration

```bash
# Use nullglob behavior - handle empty directories
shopt -s nullglob 2>/dev/null  # bash
setopt null_glob 2>/dev/null   # zsh

# Or check for files first
if ls docs/prps/*.md >/dev/null 2>&1; then
  for prp in docs/prps/*.md; do
    # ...
  done
else
  echo "No PRPs found"
fi
```

### With find (more portable)

```bash
# Use find with -print0 for safe filename handling
find docs/prps -name "*.md" -type f -print0 2>/dev/null | while IFS= read -r -d '' prp; do
  prp_name=$(basename "$prp")
  # ...
done
```

## Output Formatting

### Table Output

```bash
# Consistent table format with pipes
printf "%-30s | %-12s | %s\n" "Name" "Status" "Confidence"
printf "%-30s | %-12s | %s\n" "----" "------" "----------"
for prp in docs/prps/*.md; do
  prp_name=$(basename "$prp" .md)
  prp_status=$(head -50 "$prp" | grep -m1 "^status:" | sed 's/^[^:]*:[[:space:]]*//' || true)
  prp_confidence=$(head -50 "$prp" | grep -m1 "^confidence:" | sed 's/^[^:]*:[[:space:]]*//' || true)
  printf "%-30s | %-12s | %s\n" "$prp_name" "${prp_status:-N/A}" "${prp_confidence:-N/A}"
done
```

### JSON Output (for parsing)

```bash
# Generate JSON array for machine consumption
echo "["
first=true
for prp in docs/prps/*.md; do
  prp_name=$(basename "$prp" .md)
  prp_status=$(head -50 "$prp" | grep -m1 "^status:" | sed 's/^[^:]*:[[:space:]]*//' || true)

  $first || echo ","
  first=false
  printf '  {"name": "%s", "status": "%s"}' "$prp_name" "${prp_status:-unknown}"
done
echo ""
echo "]"
```

## Quick Reference

### Frontmatter Extraction One-Liner

```bash
# Template - replace FIELD and use safe variable name
item_FIELD=$(head -50 "$file" | grep -m1 "^FIELD:" | sed 's/^[^:]*:[[:space:]]*//' || true)
```

### Common Extractions

| Field | Safe Variable | Pattern |
|-------|---------------|---------|
| status | `doc_status` | `head -50 "$f" \| grep -m1 "^status:" \| sed 's/^[^:]*:[[:space:]]*//'` |
| confidence | `confidence` | `head -50 "$f" \| grep -m1 "^confidence:" \| sed 's/^[^:]*:[[:space:]]*//'` |
| domain | `doc_domain` | `head -50 "$f" \| grep -m1 "^domain:" \| sed 's/^[^:]*:[[:space:]]*//'` |
| created | `created_date` | `head -50 "$f" \| grep -m1 "^created:" \| sed 's/^[^:]*:[[:space:]]*//'` |
| modified | `modified_date` | `head -50 "$f" \| grep -m1 "^modified:" \| sed 's/^[^:]*:[[:space:]]*//'` |

## BashTool Login Shell Behavior (2.1.51+)

As of Claude Code 2.1.51, the BashTool skips the login shell `-l` flag by default when a shell snapshot is available. This means `.bash_profile` and `.profile` are not sourced on every command. Environment setup that depends on login shell initialization should use `SessionStart` hooks or `CLAUDE_ENV_FILE` instead.

## Bash Version Requirement

Scripts require **bash 5+**, with one exception: a hook that fails closed
(`"onFailure": "block"`) must also parse and exit 0 on macOS `/bin/bash` 3.2
where it does not apply (`hook-block-vs-nudge.md`). macOS ships bash 3.2 (GPLv2); install a modern version via Homebrew:

```bash
brew install bash
```

Homebrew bash installs to `/opt/homebrew/bin/bash` and takes priority in `$PATH`. All scripts use `#!/usr/bin/env bash` shebangs, so no system replacement is needed.

### Bash 5+ Features Available

These features are safe to use in every script outside that exception:

| Feature | Example |
|---------|---------|
| Associative arrays | `declare -A map=([key]=value)` |
| `mapfile` / `readarray` | `mapfile -t lines < file.txt` |
| `${var,,}` / `${var^^}` | Lowercase/uppercase without `tr` |
| `${var@Q}` | Shell-quoted expansion |
| Nameref variables | `declare -n ref=varname` |

### Plugin Directory Discovery

Exclude `.claude-plugin` (hidden metadata directory) from `plugins/*-plugin` globs:

```bash
find . -mindepth 2 -maxdepth 2 -type d -path './plugins/*-plugin' -not -name '.claude-plugin' -print0
```

### zsh Eats `:x` After an Unbraced Parameter — Brace SHAs in Refspecs

The Bash **tool** runs commands under the user's shell, which on this machine is
**zsh**. zsh applies *history modifiers* to an unbraced parameter expansion, so
`"$var:refs/..."` silently loses the `:r` — it is parsed as `${var}` with the
`:r` (rootname) modifier applied. bash leaves it alone, so the bug appears only
in the interactive/agent path, never in a `#!/usr/bin/env bash` script.

```
$ zsh -c 'sha=abc123def; print -r -- "$sha:refs/heads/x"'
abc123defefs/heads/x          # the ":r" was consumed — note the missing ':r'

$ zsh -c 'sha=abc123def; print -r -- "${sha}:refs/heads/x"'
abc123def:refs/heads/x        # correct
```

This lands squarely on the **push-by-explicit-SHA** discipline that
`~/.claude/rules/git-hazards.md` and `git-plugin:git-merge-hazards` mandate for
shared checkouts — the one command shape most likely to carry `<sha>:refs/heads/...`:

```
# Wrong under zsh — git rejects it with a confusing "src refspec ... does not match any"
git push --force-with-lease origin "$sha:refs/heads/$branch"

# Right — brace every parameter followed by ':'
git push --force-with-lease origin "${sha}:refs/heads/${branch}"
```

The failure is loud (`error: src refspec … does not match any`) but the *reason*
is not: the printed refspec looks almost right, and the natural reading is that
the SHA is bad. **Brace any parameter immediately followed by `:`** — cheap,
and it makes the same line correct in both shells.

### GNU vs BSD Tool Differences

Even with bash 5+, some CLI tools differ between macOS (BSD) and Linux (GNU). Use portable patterns for:

| Tool | macOS (BSD) | Linux (GNU) | Portable |
|------|-------------|-------------|----------|
| `date` | `date -j -f "%Y-%m-%d %H:%M:%S" "$d 00:00:00"` | `date -d "$d 00:00:00"` | Pin the time component (see below) |
| `sed -i` | `sed -i ''` | `sed -i` | Use `sed -i.bak` + `rm` |
| `grep -P` | Not available | PCRE support | Use `grep -E` (extended regex) |
| `grep -r <one file>` | Prints `file:line:text` | Prints `line:text` | Always pass `-H` (see below) |
| `stat` (file mode) | `stat -f '%Lp'` | `stat -c '%a'` | `python3 -c 'import os,sys; print(oct(os.stat(sys.argv[1]).st_mode & 0o7777)[2:])'` (see below) |

#### `stat -f … || stat -c …` is not a portable fallback

`stat -f '%Lp' "$f" 2>/dev/null || stat -c '%a' "$f"` reads as "try BSD, else
GNU", but on GNU `-f` means *filesystem* status. It treats `'%Lp'` as a second
file name, prints the filesystem block to stdout and exits 1, so the fallback
runs and the captured value is that block followed by the mode. Every mode
comparison then fails on Linux while passing on macOS (2026-11,
`scripts/tests/test-set-adapter-plugins.sh`, three checks red in CI). Read the
mode with python3, as above; the same applies to any `stat` format flag.

#### `grep -r` on a *single* file omits the filename on GNU, keeps it on BSD

A guard that greps a **file list** and parses `FILE:LINE:TEXT` works on macOS and
silently mis-parses on Linux **whenever the list happens to hold one entry**:
GNU grep drops the filename prefix for a single file argument, BSD keeps it. The
parse then shifts by one field and reads the line number as the filename.

```sh
# Wrong — correct on BSD, off-by-one-field on GNU when "${files[@]}" has one element
grep -rn -F "$pattern" "${files[@]}"       # GNU single-file: "2:gh api ..."

# Right — -H forces the prefix on both
grep -rHn -F "$pattern" "${files[@]}"      # always: "./path/run.sh:2:gh api ..."
```

The failure is **invisible locally and only reproduces in CI**, which is the
whole hazard: `scripts/check-dead-api-endpoints.sh` was 17/17 green on macOS and
failed one assertion on the first Linux run, reporting `FILE=2`. Nothing short
of running on both platforms catches it — a fixture cannot, because the fixture
runs on whichever grep the author has.

Same shape as the `date` traps below: a default that differs by implementation,
where the portable form costs one flag. **Pass `-H` in any `grep` whose output
you parse by field**, regardless of how many files you expect — "expect" is
doing load-bearing work in that sentence, and a fixture with one file is exactly
the case that triggers it.

#### A sandbox PATH built with `command -v` has no `echo`, and GNU `xargs` needs one

Test harnesses that stub tools often build a restricted PATH by linking real
utilities: `real=$(command -v "$tool")`, then `ln -s` it when it is an absolute
path. For a shell builtin (`echo`, `printf`, `true`, `false`) `command -v`
prints only the bare name, so the link is skipped. GNU `xargs` with no command
runs `echo` through PATH and fails in that sandbox, so `cmd | xargs` returns
empty. BSD `xargs` uses `/bin/echo` directly, so the macOS run passes.

```bash
real=$(command -v "$tool")   # Wrong: "echo" for a builtin, never linked
real=$(type -P "$tool")      # Right: /usr/bin/echo, the file on PATH
```

Observed 2026-12-18 (networking-plugin `network-health-check`, PR #4110): the
contract suite passed 214/214 on macOS and failed one assertion on Linux CI.
The IPv6 router list piped through `xargs` was empty. An `ubuntu:24.04`
container reproduced it (213/214 before the fix, 214/214 after).

#### BSD `date` fills unspecified time fields with the *current* time

`date -j -f "%Y-%m-%d" "$d" "+%s"` does **not** parse a bare date as
midnight on BSD/macOS — it fills the unspecified hour/minute/second with
the **current wall-clock time**. So the same date string parsed a second
apart returns epochs that differ by one second:

```bash
date -j -f "%Y-%m-%d" "2026-06-21" "+%s"   # 1782064565
date -j -f "%Y-%m-%d" "2026-06-21" "+%s"   # 1782064566  ← same date, +1s
```

Any code that parses two dates separately and compares them (`-gt`, `-lt`)
is then **non-deterministic**: an `equal` comparison flips to `newer`
whenever the two `date` calls straddle a second boundary. This was the
root cause of the `check-driver-freshness.sh` flake (#1704 / PR #1764),
where a dependency date equal to the driver's review date intermittently
compared as newer.

Fix: parse an explicit `00:00:00` so the epoch is a pure function of the
date on both platforms. (GNU `date -d "$d"` already parses a bare date as
midnight, but pinning the time keeps both branches identical.)

```bash
# Cross-platform date → epoch — deterministic (time-of-day independent)
if date -j -f "%Y-%m-%d %H:%M:%S" "$past_date 00:00:00" "+%s" >/dev/null 2>&1; then
  past_ts=$(date -j -f "%Y-%m-%d %H:%M:%S" "$past_date 00:00:00" "+%s")  # BSD/macOS
elif date -d "$past_date 00:00:00" "+%s" >/dev/null 2>&1; then
  past_ts=$(date -d "$past_date 00:00:00" "+%s")                        # GNU/Linux
fi
```

#### BSD `date` has no `%N` — millisecond timing needs python/perl

GNU `date +%s%3N` (Unix seconds + zero-padded milliseconds) is a common way to
time a command to sub-second precision. **BSD/macOS `date` does not support
`%N`** — it emits the literal character `N`, so `date +%s%3N` returns garbage
like `17830708663N` (a valid-looking integer with a trailing `N`), not
milliseconds. The failure is silent: the string is truncated/parsed into a
number and the elapsed math is nonsense (or a whole-second `date +%s` reads `0`
for anything sub-second — an M4 finishes a 10M-iteration loop in <1s).

```bash
# Wrong on macOS: %N is literal, and whole-second %s reads 0 for fast ops
start=$(date +%s%3N)   # → 17830708663N  (BSD emits a literal 'N')
```

Portable millisecond timestamp — python3 or perl (both present on macOS),
falling back to whole-second `date`:

```bash
now_ms() {
  if command -v python3 &>/dev/null; then python3 -c 'import time; print(int(time.time()*1000))'
  elif command -v perl &>/dev/null; then perl -MTime::HiRes=time -e 'print int(time()*1000)'
  else echo $(( $(date +%s) * 1000 )); fi
}
start=$(now_ms); some_command; echo "$(( $(now_ms) - start )) ms"
```

For timing a script *you* invoke (a benchmark), prefer measuring inside the
interpreter it already runs — e.g. have the Python step print
`int((time.perf_counter()-t)*1000)` itself — over wrapping it in shell `date`.

## Checklist for New Commands

- [ ] Variable names use prefixed form (e.g., `doc_status` instead of `status`)
- [ ] Frontmatter extraction uses `head -50 | grep -m1 "^field:" | sed ...` pattern
- [ ] Error handling with `|| true` or `|| echo ""`
- [ ] Default values with `${var:-default}`
- [ ] File iteration handles empty directories
- [ ] Output format is consistent (table or JSON)
- [ ] Plugin discovery excludes `.claude-plugin` directory
