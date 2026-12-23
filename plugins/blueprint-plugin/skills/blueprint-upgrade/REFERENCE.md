# Blueprint Upgrade — Reference

Reference templates for `/blueprint:upgrade`: the standard upgrade report template emitted by step 10, the post-migration assertion, and the rollback procedure.

## Step 10 Report Template

Include a section only when its migration ran:

```
Blueprint upgraded successfully!

v{previous} → v{format_version now in the manifest}

Migrations run: {list, e.g. 3.3 → 3.4, 3.4 → 3.5}

{v1.x → v2.0:}
Documents moved to docs/: {n} PRDs, {n} ADRs, {n} PRPs

{v2.x → v3.0:}
State files moved to docs/blueprint/: {list}
Generated rules (.claude/rules/): {n} converted from skills, {n} with kept modifications
Removed: .claude/blueprints/

{v3.1 → v3.2:}
Task registry: {n} tasks, scheduling: {user choice}

{v3.2 → v3.3:}
Workspace role: {root|child|standalone}

{v3.3 → v3.4:}
Autonomy level: {0|1}

{v3.4 → v3.5:}
id_registry reconciled: {n} updated, {n} pruned

{Step 3d applied:}
Re-keyed or re-hashed rules: {MIGRATED}   Retired keys removed: {RETIRED_REMOVED}
{ISSUES: lines left for the user}

Manifest schema: {STATUS from the check}{, remaining AT= pointers}
```

## Post-Migration Assertion

After any version bump, verify `format_version` actually changed to the target (`3.5.0` at the end of the upgrade). This catches silent failures where `jq` operated on the wrong path and exited 0 with empty output:

```bash
actual=$(jq -r '.format_version' "$MANIFEST")
if [[ "$actual" != "$target" ]]; then
  echo "ERROR: Migration failed — format_version is '$actual', expected '$target'"
  echo "Check that $MANIFEST was written correctly and rerun the migration step."
else
  echo "Migration verified: format_version = $actual in $MANIFEST"
fi
```

## Rollback

If upgrade fails:
- Check git status for changes made
- With git, restore the tracked files under `.claude/` and `docs/blueprint/` from `HEAD`, in the index and the working tree both (restoring from the index alone brings back a staged migration). This also discards every other uncommitted edit there, so ask the user first
- Files the migration created are untracked: remove only those
- Manually move content back if needed
- Report specific failure point for debugging
