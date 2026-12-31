---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: bun-lockfile-update
description: "Bun lockfile update (bun.lock): bun update, regeneration, security audits. Use when updating dependencies, resolving lockfile conflicts, or regenerating bun.lock."
allowed-tools: Bash(bun update *), Bash(bun install *), Bash(bun outdated *), Bash(bun audit *), Bash(bun why *), Bash(bun pm ls *), Bash(bun pm diff *), Bash(bunx knip --dependencies), Bash(bun test *), Bash(bun run build *), Bash(bun run lint *), Bash(git status *), Bash(git diff *), Bash(git add *), Bash(git commit *), Bash(git checkout *), Read, Grep, Glob
---

# Bun Lockfile Update

Comprehensive guidance for updating Bun lockfiles (`bun.lock`) with proper dependency management practices.

## When to Use This Skill

| Use this skill when... | Run `bun outdated` instead when... |
|---|---|
| Running `bun update` to refresh dependencies | Auditing what is outdated without changing anything |
| Resolving a `bun.lock` merge conflict by regenerating | Reviewing major version gaps before deciding to upgrade |
| Patching a security vulnerability in a specific package | Listing newer versions for a single package |
| Performing a major version upgrade workflow | Use bun-install when bootstrapping a fresh checkout |

## Auto-Invocation Triggers

Use this skill automatically when:
- User requests lockfile update or dependency refresh
- User mentions outdated dependencies or security vulnerabilities
- User wants to update specific packages or all dependencies
- Lockfile conflicts occur during git operations
- User needs to audit or verify dependency integrity

## Core Commands

### Update All Dependencies
```bash
# Newest versions the ranges in package.json allow, transitive ones included.
# Rewrites package.json too: ^4.17.0 becomes ^4.18.1
bun update

# Newest versions, ignoring the ranges
bun update --latest
```

### Update Specific Dependencies
```bash
# Update specific package(s) to latest compatible version
bun update <package-name>
bun update <package1> <package2>

# Update specific package to latest version (ignoring semver range)
bun update --latest <package-name>
```

### Regenerate Lockfile
```bash
# Resolve everything again from package.json
rm bun.lock
bun install
```

Every package without an exact pin moves to the newest version its range allows,
so review it like `bun update`. `bun install --force` reinstalls packages and
keeps the locked versions; it does not regenerate anything.

## Update Strategies

### 1. Safe Update (Recommended)
Respects semver ranges in `package.json`:

```bash
# Updates within semver constraints (^1.2.3 → 1.x.x, ~1.2.3 → 1.2.x)
bun update

# Review changes
git diff bun.lock package.json

# Test thoroughly
bun test
bun run build
```

**When to use:**
- Regular maintenance updates
- CI/CD pipeline updates
- Production deployments
- When stability is priority

### 2. Aggressive Update
Updates to absolute latest versions:

```bash
# Ignores the ranges in package.json and rewrites them
bun update --latest

# Review ALL changes carefully
git diff bun.lock package.json

# Test exhaustively (breaking changes likely)
bun test
bun run build
bun run lint
```

**When to use:**
- Major version upgrades
- Modernization efforts
- Security vulnerability fixes requiring latest versions
- Development/experimental branches

### 3. Selective Update
Updates specific packages only:

```bash
# Update one critical package
bun update lodash

# Update multiple related packages
bun update @types/node @types/react @types/react-dom

# Update to latest version (ignore semver)
bun update --latest typescript
```

**When to use:**
- Targeted security patches
- Specific bug fixes
- Gradual migration strategies
- Reducing blast radius of changes

## Best Practices Workflow

### Pre-Update Checklist
1. **Start from a clean working tree**, so the diff shows only the update. If
   `git status --short` lists other changes, ask the user what to do with them:
   ```bash
   git status --short
   ```

2. **Check for outdated packages:**
   ```bash
   bun outdated
   ```

3. **Review security advisories** (exits 1 when it finds any):
   ```bash
   bun audit
   ```

### Update Process
1. **Choose strategy:** Safe, aggressive, or selective
2. **Execute update command**
3. **Review changes:**
   ```bash
   git diff bun.lock package.json
   ```

### Post-Update Validation
1. **Verify installation:**
   ```bash
   rm -rf node_modules
   bun install
   ```

2. **Run test suite:**
   ```bash
   bun test
   ```

3. **Run build:**
   ```bash
   bun run build
   ```

4. **Run linting:**
   ```bash
   bun run lint
   ```

5. **Test application manually:**
   - Critical user flows
   - Edge cases
   - Cross-browser testing (if web app)

### Commit Changes
Commit both files: a plain `bun update` changes `package.json` as well.

```bash
git add bun.lock package.json
git commit -m "chore(deps): update dependencies"
```

For major upgrades, name them in the body (`React 18 → 19`). Leave out a
`BREAKING CHANGE:` footer unless your own package's API breaks: release tools
read it as a major release of your package.

## Common Scenarios

Step-by-step sequences for regular maintenance, a security vulnerability, a major
version upgrade, a `bun.lock` merge conflict, and a dependency audit are in
[references/scenarios.md](references/scenarios.md).

## Bun-Specific Features

### Lockfile Format (`bun.lock`)
- Since **Bun 1.2** the default lockfile is the text-based `bun.lock` (JSONC) —
  human-readable and reviewable in `git diff` / PRs.
- Bun still reads the legacy binary `bun.lockb` and keeps using it. Migrate with
  `bun install --save-text-lockfile --frozen-lockfile --lockfile-only`, then
  commit `bun.lock` and the removal of `bun.lockb`.
- Bun cannot parse a `bun.lock` with conflict markers. It warns `Ignoring
  lockfile`, resolves everything again and exits 0, so unrelated versions move.
  Use the merge conflict sequence in [references/scenarios.md](references/scenarios.md).
- Commit exactly one lockfile.

### Workspaces
```bash
# Only the package.json in the current directory
bun update

# Every workspace's package.json
bun update --recursive

# One workspace
bun update --filter <workspace-name>
```

### Other lockfiles
Bun writes `bun.lock` and, with `bun install --yarn`, also a Yarn v1 `yarn.lock`.
It cannot write `package-lock.json`. In a project without `bun.lock`,
`bun install` migrates an existing npm, Yarn or pnpm lockfile.

## Troubleshooting

For lockfile corruption, peer dependency conflicts, cache issues, and version
mismatch errors, see [references/troubleshooting.md](references/troubleshooting.md).

## Security Best Practices

### Regular Audits
```bash
# Check for vulnerabilities
bun audit

# Get detailed report
bun audit --json > audit-report.json

# Upgrade vulnerable packages within their ranges; --latest goes past them
bun audit fix --dry-run
bun audit fix
```

### Automated Updates

Use **Renovate** for automated dependency PRs — it regenerates and commits
`bun.lock` natively when it patches `package.json`, so update/pin PRs ship a
synchronized lockfile with no extra configuration.

- **Prefer Renovate to Dependabot for bun projects.** Dependabot opens version
  updates for the text `bun.lock`, but no security updates for Bun, and it does
  not read `bun.lockb`. Run one of the two, not both.
- **There is no bun value for `postUpdateOptions`.** The allowed values are
  for other managers (npm, pnpm, yarn, Bundler, Go, …); an invented value (e.g. `bunDedupe`)
  fails Renovate's `allowedValues` validation and breaks the **entire**
  config. No option is needed to get a matching lockfile on update.
- **Enable `lockFileMaintenance`** for the periodic full-lockfile refresh
  (its `enabled` defaults to `false`, so set it explicitly).

```json
// renovate.json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["config:recommended"],
  "lockFileMaintenance": { "enabled": true }
}
```

### Review Dependencies
```bash
# Installed versions, and what pulled the package in
bun pm ls <package-name>
bun why <package-name>

# What changed between two published versions
bun pm diff <package-name>@1.0.0 1.1.0
```

### Lockfile Integrity
```bash
# Verify lockfile matches package.json
bun install --frozen-lockfile  # CI/CD
bun install --production       # Production; freezes the lockfile too
```

## Integration with CI/CD

### GitHub Actions Example
```yaml
- name: Install dependencies
  run: bun install --frozen-lockfile

- name: Run tests
  run: bun test
```

For scheduled updates use Renovate: a job that only runs `bun update` throws the
new lockfile away when the runner stops.

### Pre-commit Hook
`.husky/pre-commit` or similar:
```bash
#!/bin/sh
bun install --frozen-lockfile
bun test
```

## Related Skills

- `nodejs-development`: Vite, Vue and Node.js patterns
- `bun-add`, `bun-install`: adding packages and installing from the lockfile
- `git-plugin:git-branch-pr-workflow`: managing dependency update PRs
- `github-actions-plugin:github-actions-inspection`: failed lockfile checks in CI

## References

- [Bun CLI Documentation](https://bun.com/docs/pm/cli/install)
- [Bun Package Manager](https://bun.com/docs/pm/cli/pm)
- [Bun Workspaces](https://bun.com/docs/pm/workspaces)
- [Semantic Versioning](https://semver.org/)
