# Git Commit Workflow - Reference

Detailed reference material for scope guidelines, staging workflows, issue references, logical change grouping, and troubleshooting.

## Scope Guidelines

Common scopes by area:

```bash
# Feature areas
feat(auth): login system changes
feat(api): API endpoint changes
feat(ui): user interface changes
feat(db): database schema changes

# Component-specific
fix(header): navigation menu bug
fix(footer): copyright date
fix(sidebar): responsive layout

# Infrastructure
chore(deps): dependency updates
chore(ci): CI/CD configuration
chore(docker): container configuration
```

## Pre-commit Hook Integration

Pre-commit hooks often AUTO-MODIFY files (formatters, linters with autofix). This is expected behavior.

```bash
# 1. Run pre-commit checks
pre-commit run --all-files --show-diff-on-failure

# 2. Check if pre-commit modified any files
git status --porcelain
# M  src/file.ts     <- Modified by pre-commit (formatting)

# 3. Re-stage the paths of this commit that the hooks changed
git add src/file.ts

# 4. Verify pre-commit passes now
pre-commit run --all-files  # Should exit 0

# 5. Commit with all changes
git commit -m "feat(feature): add feature with formatting fixes"
```

**Understanding Pre-commit Exit Codes:**
- Exit 0: All hooks passed
- Exit 1: Hook failed OR files were modified (re-stage and re-run)

Pre-commit file modifications are normal - stage them and proceed with the commit.

## Logical Change Grouping

### Group Related Changes

```bash
# Example: Authentication feature with multiple files
# Group 1: Core implementation
git add src/auth/oauth.ts
git add src/auth/token.ts
git commit -m "feat(auth): implement OAuth2 token handling"

# Group 2: Tests
git add tests/auth/oauth.test.ts
git add tests/auth/token.test.ts
git commit -m "test(auth): add OAuth2 integration tests"

# Group 3: Documentation
git add docs/api/authentication.md
git add README.md
git commit -m "docs(auth): document OAuth2 flow"
```

### Separate Concerns

```bash
# Example: Mixed changes
# Separate linter fixes from feature work

# Group 1: Linter/formatting (chore commit)
git add 'src/**/*.ts'  # quoted, so git expands ** (only formatting changes)
git add .eslintrc
git commit -m "chore(lint): apply ESLint fixes and update config"

# Group 2: Feature implementation (feat commit)
git add src/feature/implementation.ts
git add tests/feature.test.ts
git commit -m "feat(feature): add new user management feature"
```

### Change Classification

**Linter/Formatting Group:**
- Whitespace-only changes
- Lock files (package-lock.json, Cargo.lock)
- Auto-generated linter configs
- Commit type: `chore`

**Feature/Fix Groups:**
- Implementation code
- Related tests
- Relevant documentation
- Commit type: `feat`, `fix`, `refactor`

**Documentation Group:**
- README updates
- API documentation
- User guides
- Commit type: `docs`

## GitHub Issue References (Autolink Format)

**ALWAYS reference related GitHub issues in commit messages.** This creates traceability, enables project management, and provides context for future code archaeology.

### Autolink Reference Formats

GitHub automatically converts these patterns into clickable links:

| Format | Example | Use Case |
|--------|---------|----------|
| `#N` | `#123` | Same repository issue/PR |
| `GH-N` | `GH-123` | Alternative same-repo format |
| `owner/repo#N` | `octo-org/api#456` | Cross-repository reference |

### Closing Keywords

GitHub recognizes **9 keywords** that close an issue when they reach the default branch, from a merged PR's body **or from any commit message that lands there**:

| Keyword | Variants | Effect |
|---------|----------|--------|
| close | `close`, `closes`, `closed` | Closes the issue |
| fix | `fix`, `fixes`, `fixed` | Closes the issue |
| resolve | `resolve`, `resolves`, `resolved` | Closes the issue |

**Write closing keywords in the PR body only, never in a commit message.** A
commit message keyword closes the issue whatever the PR body says, and under
squash with `COMMIT_MESSAGES` every branch commit message lands in the squash
body. Commit messages use `Refs #N`. Where a repo installs it, a
`no-closing-keywords` commit-msg hook rejects a closing keyword in a commit
message, and a CI check over the PR's commits rejects the PR.

### Reference Syntax Patterns

```bash
# PR body: close issue in same repository
Fixes #123
Closes #456
Resolves #789

# PR body: close issue in different repository
Fixes octo-org/octo-repo#100

# PR body: close multiple issues (use full keyword for each)
Fixes #123, fixes #456, fixes #789

# Commit message or PR body: reference without closing
Refs #234
Related to #567
See #890
```

### Formatting Flexibility

- **Case insensitive:** `FIXES #123`, `Fixes #123`, `fixes #123`
- **Optional colon:** `Fixes: #123`, `Fixes #123`
- **Whitespace:** put a space before the number: `Fixes #123`

### When to Use Each Pattern

| Scenario | Commit message | PR body |
|----------|----------------|---------|
| Bug fix that resolves an issue | `Refs #123` | `Fixes #123` |
| Feature that completes an issue | `Refs #456` | `Closes #456` |
| Work related to but not completing issue | `Refs #789` | `Refs #789` |
| Partial progress on larger issue | `Refs #101` | `Refs #101` |
| Breaking change with migration guide | `See #202` | `See #202` |

**Important:** Keywords only auto-close issues when merged to the **default branch**. PRs targeting other branches link but don't auto-close.

### Automatic Issue Detection

Before creating commits, scan open issues to find matches for staged changes:

```bash
# Fetch open issues for matching
gh issue list --state open --json number,title,labels --limit 30

# Get changed files for analysis
git diff --cached --name-only
```

**Matching Heuristics:**
- File paths mentioned in issue body -> High confidence
- Error messages or function names match -> High confidence
- Directory/component matches issue labels -> Medium confidence
- Keyword overlap in issue title -> Medium confidence

**See:** **github-issue-autodetect** skill for full detection algorithm and decision tree.

### Issue Reference Examples

```bash
# Bug fix for an issue (the PR body carries "Fixes #123")
git commit -m "fix(api): handle timeout

Refs #123"

# Feature linked to multiple issues (the PR body carries "Closes #457, closes #458")
git commit -m "feat(ui): redesign dashboard

Implements designs from #456
Refs #457, #458"

# Cross-repository reference
git commit -m "fix(shared): resolve validation bug

Refs org/shared-lib#42"

# Breaking change with migration reference
git commit -m "feat(api)!: change authentication

BREAKING CHANGE: API key format changed.
See migration guide: #789"

# Reference without closing (use "Refs" or "Related to")
git commit -m "refactor(auth): extract token validation

Refs #234"
```

## Workflow Examples

### Complete Staging and Commit Flow

```bash
# 1. Check current state
git status

# 2. Run pre-commit checks
pre-commit run --all-files

# 3. Stage files explicitly
git add src/feature.ts
git add tests/feature.test.ts

# 4. Review what's staged
git status
git diff --cached --stat

# 5. Commit with conventional message
git commit -m "feat(feature): add new capability

Implements X feature with Y functionality.
Includes unit tests and integration tests.

Refs #123"

# 6. Verify commit
git log -1 --stat
```

### Amending Commits

```bash
# Fix last commit (before pushing)
git add forgotten-file.ts
git commit --amend --no-edit

# Update commit message
git commit --amend -m "feat(auth): improved OAuth2 implementation"
```

### Interactive Staging

```bash
# Stage parts of a file
git add -p file.ts

# Review hunks and choose:
# y - stage this hunk
# n - do not stage
# s - split into smaller hunks
# e - manually edit hunk
```

## Troubleshooting

### Accidentally Staged Wrong Files

```bash
# Unstage specific file
git restore --staged wrong-file.ts

# Unstage all
git restore --staged .
```

### Wrong Commit Message

```bash
# Amend last commit message (before push)
git commit --amend -m "corrected message"

# After push (prefer pre-push correction when possible)
git commit --amend -m "corrected message"
git push --force-with-lease origin branch-name
```

### Forgot to Add File to Last Commit

```bash
# Add file and amend
git add forgotten-file.ts
git commit --amend --no-edit
```

### Need to Split Last Commit

```bash
# Undo last commit but keep changes staged
git reset --soft HEAD~1

# Unstage all
git restore --staged .

# Stage and commit in groups
git add group1-file.ts
git commit -m "first logical group"

git add group2-file.ts
git commit -m "second logical group"
```

## Bulk-edit / per-plugin commit loops

### Why inline loops fail

| Pattern | What blocks it |
|---------|----------------|
| `for d in a b c; do git add "$d/" && git commit -m "..."; done` | `bash-antipatterns.sh` blocks `git add ... && git commit ...` — chaining index-modifying git commands risks an `index.lock` race condition |
| `git add -A`, `git add --all`, `git add .` | `bash-antipatterns.sh` blocks broad staging — sweeps in `.env`, large binaries, and **any coworker session's in-flight files** in a shared checkout (see `.claude/rules/agent-coworker-detection.md`) |
| Repeating `git add <paths>; git commit -m "..."` as separate Bash tool calls per plugin | Works, but ~3 tool calls × N plugins becomes hundreds of round-trips for a 40-plugin sweep |

### Canonical recipe

Write the loop to `/tmp/commit-loop-<slug>.sh`, then run it in **one** Bash call. The hook treats the file as a script, not a chain — index-modifying commands are sequential within bash, not racing through separate tool invocations.

```bash
#!/bin/bash
# /tmp/commit-loop-trim-descriptions.sh
set -uo pipefail
cd "$REPO_ROOT" || exit 1

for p in plugin-a plugin-b plugin-c; do
  # Skip plugins with nothing staged or modified inside them
  [ -z "$(git status --porcelain "$p/")" ] && continue

  git add "$p/skills/"            # explicit path, never -A or .
  git commit -m "docs($p): trim skill descriptions for listing budget"
done
```

Invoke once:

```bash
bash /tmp/commit-loop-trim-descriptions.sh
```

Each iteration runs pre-commit hooks and produces a clean per-plugin commit. Use `;` or newlines (not `&&`) between `git add` and `git commit` inside the script.

### Failure recovery

If the loop aborts mid-way (a pre-commit hook fails on plugin K of N), the commits for plugins 1..K-1 have **already landed** — they are not rolled back. Recovery rules:

| Situation | Action |
|-----------|--------|
| Pre-commit hook caught a real issue in plugin K | Fix the issue, re-run the script — the `[ -z ... ] && continue` guard skips plugins with no remaining changes |
| Script re-run picks up plugin K's leftover staged paths | Good — the unstaged-or-staged check via `git status --porcelain "$p/"` catches both |
| You want to skip plugin K and continue | Edit the script to remove plugin K from the list, re-run |

Do **not** re-stage paths that already committed cleanly; `git status` is the source of truth for what's left.
