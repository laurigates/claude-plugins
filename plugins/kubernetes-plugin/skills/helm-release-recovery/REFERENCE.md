# Helm Release Recovery - Reference

Detailed reference material for Helm release recovery.

## Additional Recovery Scenarios

### Scenario 3: Failed Upgrade - Partial Deployment

**Symptoms:**
- Some resources updated, others not
- Mixed old/new versions running
- Application in inconsistent state

**Recovery Steps:**

```bash
# 1. Assess current state
helm status myapp --namespace production
kubectl get pods -n production -l app.kubernetes.io/instance=myapp

# 2. Check recent history
helm history myapp --namespace production

# 3. Identify last successful revision
# After a failed upgrade it still shows STATUS=deployed; older good ones are
# "superseded". Skip "failed"

# 4. Roll back
helm rollback myapp <good-revision> \
  --namespace production \
  --cleanup-on-fail \
  --wait \
  --timeout 10m

# 5. If patching fails (for example an immutable field), replace the resources.
#    This deletes and recreates them, so expect downtime
helm rollback myapp <good-revision> \
  --namespace production \
  --force-replace \
  --server-side=false \
  --wait

# If pods still run the old spec, restart the workload
kubectl rollout restart deployment/<name> -n production

# 6. Verify all pods are consistent
kubectl get pods -n production -l app.kubernetes.io/instance=myapp -o wide
```

### Scenario 4: Can't Rollback - Revision or Release Not Found

**Symptoms:**
```
Error: release has no 7 version
Error: release: not found
```

**Causes:**
- The revision was pruned by `--history-max` (default 10), or its secret was deleted
- Wrong namespace or context
- The release uses another storage backend (`HELM_DRIVER`)

**Recovery Steps:**

```bash
# 1. Check if release actually exists
helm list --all-namespaces | grep myapp

# 2. Check for secrets (Helm storage)
kubectl get secrets -n production -l owner=helm,name=myapp

# 3. If secrets exist, check their data
kubectl get secret sh.helm.release.v1.myapp.v1 -n production -o yaml

# Option A: Uninstall and reinstall (data loss risk)
helm uninstall myapp --namespace production
helm install myapp ./chart --namespace production

# Option B: Adopt the existing resources into a new release (no downtime)
helm install myapp ./chart --namespace production --take-ownership
```

`--take-ownership` (Helm 3.17 and later) skips the ownership check that otherwise fails with `invalid ownership metadata`. On older versions, set the metadata by hand on each resource first:

```bash
kubectl annotate <resource-type> <name> \
  meta.helm.sh/release-name=myapp \
  meta.helm.sh/release-namespace=production \
  -n production
kubectl label <resource-type> <name> \
  app.kubernetes.io/managed-by=Helm \
  -n production
```

### Scenario 5: Rollback Itself Failed

**Symptoms:**
`helm rollback` exits non-zero and `helm history` shows a new `failed` revision described as a rollback.

**Recovery Steps:**

```bash
# 1. Check current state
helm status myapp --namespace production
kubectl get all -n production -l app.kubernetes.io/instance=myapp

# 2. Try rollback with different flags
# Option A: Rollback without hooks
helm rollback myapp <revision> \
  --namespace production \
  --no-hooks \
  --wait

# Option B: Replace resources instead of patching (causes downtime)
helm rollback myapp <revision> \
  --namespace production \
  --force-replace \
  --server-side=false \
  --cleanup-on-fail

# Option C: Manual resource cleanup then rollback
kubectl delete job -n production -l app.kubernetes.io/instance=myapp
helm rollback myapp <revision> --namespace production --wait

# Option D: Nuclear option - uninstall and reinstall
# Get current values first
# (-o yaml: the default output starts with a header line that is not a value)
helm get values myapp -n production -o yaml > backup-values.yaml

# Uninstall
helm uninstall myapp --namespace production

# Reinstall with backed up values
helm install myapp ./chart \
  --namespace production \
  -f backup-values.yaml \
  --rollback-on-failure --wait
```

### Scenario 6: Cascading Failures Across Environments

**Symptoms:**
- Bad deploy rolled out to multiple environments
- Need to rollback dev, staging, and prod

**Recovery Workflow:**

```bash
# 1. Identify the last known good revision in EACH environment; revision
#    numbers are counted per release, so they differ between namespaces
helm history myapp --namespace production
helm history myapp --namespace staging

# 2. Stop any ongoing deployments
# Cancel CI/CD pipelines, ArgoCD syncs, etc.

# 3. Roll back production first, then staging and dev
# Production (highest priority)
helm rollback myapp <good-revision> \
  --namespace production \
  --wait \
  --timeout 10m

# Verify prod is stable
kubectl get pods -n production -l app.kubernetes.io/instance=myapp
# Run smoke tests

# Staging
helm rollback myapp <good-revision> \
  --namespace staging \
  --wait

# Dev (lowest priority, optional)
helm rollback myapp <good-revision> \
  --namespace dev

# 4. Update deployment configs to prevent re-deploy
# Pin version in values files
# Update ArgoCD target revision
# Tag git commit as known-good

# 5. Post-mortem
# Document what went wrong
# Update CI/CD to prevent similar issues
```

## History Management

### Limit Revision History

```bash
# Set max revisions during upgrade/install
helm upgrade myapp ./chart \
  --namespace production \
  --history-max 5  # Keep only the last 5 revisions

# Default is 10 revisions
# Set to 0 for unlimited (not recommended)
```

### Clean Up Old Revisions

```bash
# Revisions are automatically pruned based on --history-max

# Manual cleanup (advanced):
# Find old Helm secrets
kubectl get secrets -n production \
  -l owner=helm,name=myapp \
  --sort-by=.metadata.creationTimestamp

# Delete specific revision secret (DANGEROUS)
kubectl delete secret sh.helm.release.v1.myapp.v1 -n production
```

### Preserve History on Uninstall

```bash
# Keep history after uninstall (allows rollback)
helm uninstall myapp \
  --namespace production \
  --keep-history

# List uninstalled releases
helm list --namespace production --uninstalled

# Rollback uninstalled release (recreates it)
helm rollback myapp <revision> --namespace production
```

## Automatic Rollback (Prevention)

### Roll Back on Failure

```bash
# Automatically rollback on failure
helm upgrade myapp ./chart \
  --namespace production \
  --rollback-on-failure \
  --wait \
  --timeout 5m

# Equivalent to:
# 1. Upgrade
# 2. If fails, automatically: helm rollback myapp
```

**What it gives you:**
- Prevents partial deployments
- Automatic recovery from failed upgrades
- No manual intervention needed
- Maintains release in known-good state

**Behavior:**
- On success: Release marked as deployed
- On failure: Automatic rollback to previous revision
- On timeout: Automatic rollback
- First install: there is no revision to return to, so the release is uninstalled
- Resources the failed upgrade created are deleted with `--cleanup-on-fail`

### Best Practices for Automatic Rollback

Use it for production deployments:
```bash
helm upgrade myapp ./chart -n prod --rollback-on-failure --wait --timeout 10m
```

Set appropriate timeout for your application:
```bash
# Large database: longer timeout
helm upgrade db ./chart -n prod --rollback-on-failure --wait --timeout 30m

# Simple API: shorter timeout
helm upgrade api ./chart -n prod --rollback-on-failure --wait --timeout 5m
```

To debug a failing release, leave the flag out (or dry-run), so the failed resources stay for inspection:
```bash
helm upgrade myapp ./chart -n dev --dry-run=server --debug
```

## Recovery Best Practices

### Pre-Upgrade Backup

Capture state before upgrades:
```bash
# Before upgrade
helm get values myapp -n prod -o yaml > backup-values.yaml
helm get manifest myapp -n prod > backup-manifest.yaml
kubectl get all -n prod -l app.kubernetes.io/instance=myapp -o yaml > backup-resources.yaml

# Upgrade
helm upgrade myapp ./chart -n prod --rollback-on-failure

# If needed, restore from backups
```

### Progressive Rollout

Deploy to lower environments first:
```bash
# 1. Dev
helm upgrade myapp ./chart -n dev --rollback-on-failure
# Test thoroughly

# 2. Staging
helm upgrade myapp ./chart -n staging --rollback-on-failure
# More testing

# 3. Production (with caution)
helm upgrade myapp ./chart -n prod --rollback-on-failure --timeout 10m
```

### Monitor During Deployment

Watch deployment progress:
```bash
# Terminal 1: Upgrade
helm upgrade myapp ./chart -n prod --rollback-on-failure --wait --timeout 10m

# Terminal 2: Watch pods
watch -n 2 kubectl get pods -n prod -l app.kubernetes.io/instance=myapp

# Terminal 3: Watch events
kubectl get events -n prod --watch --field-selector involvedObject.kind=Pod

# Terminal 4: Application logs
stern -n prod myapp
```

### Test Rollback Procedures

Practice rollback in non-prod:
```bash
# In dev/staging:
# 1. Deploy known-good version
helm upgrade myapp ./chart -n dev --rollback-on-failure

# 2. Deploy bad version intentionally
helm upgrade myapp ./bad-chart -n dev --set breakApp=true

# 3. Practice rollback
helm rollback myapp -n dev --wait

# 4. Verify recovery
helm status myapp -n dev
```

### Document Known-Good Revisions

Tag stable releases:
```bash
# After successful deploy and verification
helm history myapp -n prod

# Document revision in runbook:
# "Last known good: Revision 5 (v1.2.3) deployed <date>"

# Use git tags for chart versions
git tag -a v1.2.3 -m "Stable release, Helm revision 5 in prod"
```

## Troubleshooting Recovery Issues

### Issue: Rollback Hangs

```bash
# Increase timeout
helm rollback myapp <revision> -n prod --wait --timeout 15m

# Do not wait: leave out --wait and, if a hook is what hangs, skip hooks
helm rollback myapp <revision> -n prod --no-hooks
```

### Issue: Resources Not Reverting

```bash
# Check what's actually deployed
helm get manifest myapp -n prod | kubectl diff -f -

# (kubectl diff exits 1 when there are differences)

# Then retry, replacing resources instead of patching them
helm rollback myapp <revision> -n prod --force-replace --server-side=false
```

### Issue: Hook Failures Blocking Rollback

```bash
# Which hooks the release has (helm.sh/hook is an annotation, so
# `kubectl get -l helm.sh/hook` never matches)
helm get hooks myapp -n prod
kubectl get jobs -n prod

# Delete failed hooks
kubectl delete job <hook-job> -n prod

# Rollback without hooks
helm rollback myapp <revision> -n prod --no-hooks
```

### Issue: Can't Determine Good Revision

```bash
# List all revisions with details
helm history myapp -n prod --output yaml

# Check each revision's values
helm get values myapp -n prod --revision 1
helm get values myapp -n prod --revision 2
helm get values myapp -n prod --revision 3

# Check manifest differences
diff \
  <(helm get manifest myapp -n prod --revision 2) \
  <(helm get manifest myapp -n prod --revision 3)

# Check git history for chart changes
git log --oneline charts/myapp/
```

## Integration with CI/CD

### Automated Rollback on Failure

```yaml
# GitHub Actions example
- name: Deploy to Production
  id: deploy
  run: |
    helm upgrade myapp ./chart \
      --namespace production \
      --rollback-on-failure \
      --wait \
      --timeout 10m
  continue-on-error: true

- name: Verify Deployment
  id: verify
  if: steps.deploy.outcome == 'success'
  run: |
    # Run smoke tests
    ./scripts/smoke-tests.sh production

- name: Rollback on Test Failure
  if: steps.verify.outcome == 'failure'
  run: |
    echo "Smoke tests failed, rolling back"
    helm rollback myapp --namespace production --wait
```

### ArgoCD Auto-Sync with Retry

```yaml
# Retries a failed sync and reverts manual drift. ArgoCD does not roll back a
# bad revision by itself, and `argocd app rollback` is refused while automated
# sync is on (unless rollback-aware automated sync is enabled): revert the
# commit in Git instead
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: myapp
spec:
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
      allowEmpty: false
    retry:
      limit: 5
      backoff:
        duration: 5s
        factor: 2
        maxDuration: 3m
```
