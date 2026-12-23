# bun-lockfile-update — Common Scenarios

Open this for the end-to-end command sequence of a specific update situation:
routine maintenance, a security patch, a major version upgrade, a `bun.lock`
merge conflict, or a dependency audit and cleanup.

## Common Scenarios

### Scenario 1: Regular Maintenance
**Goal:** Keep dependencies fresh without breaking changes

```bash
# Weekly/monthly routine
bun update
bun test
git add bun.lock package.json
git commit -m "chore(deps): update dependencies"
```

### Scenario 2: Security Vulnerability
**Goal:** Patch specific vulnerable package

```bash
# Check vulnerability report
bun audit

# Lowest safe versions within the declared ranges
bun audit fix --dry-run
bun audit fix

# Still listed because a range in package.json excludes the fix
bun audit fix --latest

# Verify fix
bun audit

# Test and commit
bun test
git add bun.lock package.json
git commit -m "fix(deps): patch <package> for CVE-XXXX-XXXXX"
```

### Scenario 3: Major Version Upgrade
**Goal:** Migrate to new major version of framework/library

```bash
# 1. Create feature branch
git checkout -b chore/upgrade-react

# 2. Update target package
bun update --latest react react-dom

# 3. Update related packages
bun update --latest @types/react @types/react-dom

# 4. Review breaking changes documentation
# (Check official migration guide)

# 5. Update code for breaking changes
# (Fix deprecated APIs, adjust imports, etc.)

# 6. Run comprehensive tests
bun test
bun run build
bun run lint

# 7. Manual testing
# (Test all critical flows)

# 8. Commit and create PR; explain the code changes in the body
git add bun.lock package.json <changed-files>
git commit -m "chore(deps): upgrade React 18 → 19"
```

### Scenario 4: Lockfile Conflict Resolution
**Goal:** Resolve merge conflict in `bun.lock`

Resolve `package.json` first, then let Bun add what the kept lockfile lacks:

```bash
# 1. Resolve package.json by hand: usually both sides' dependencies

# 2. Take one side of the lockfile whole. Its locked versions stay as they are
git checkout --ours bun.lock

# 3. Add the entries only the other side had
bun install

# 4. Verify, then commit the resolution
bun install --frozen-lockfile
bun test
git add bun.lock package.json
git commit --no-edit
```

Do not run `bun install` while `bun.lock` still has conflict markers: Bun ignores
the file and moves every package to the newest version in range.

### Scenario 5: Dependency Audit & Cleanup
**Goal:** Remove unused dependencies and update remaining

```bash
# 1. Audit dependencies
bun pm ls  # List installed packages

# 2. Check for unused dependencies
bunx knip --dependencies  # See the knip-dead-code skill

# 3. Remove unused packages
bun remove <unused-package>

# 4. Update remaining dependencies
bun update

# 5. Verify everything still works
bun test
bun run build
```
