# Helm Release Management - Reference

Detailed reference material for Helm release management.

## Helm 3 and Helm 4 flags

Check with `helm version --short`. Helm 4 is the current major version; Helm 3 is the maintenance line.

| Purpose | Helm 4 | Helm 3 |
|---------|--------|--------|
| Undo on failure | `--rollback-on-failure` (`--atomic` still works, deprecated) | `--atomic` |
| Replace instead of patch | `--force-replace --server-side=false` (`--force` deprecated) | `--force` |
| Take over conflicting fields | `--force-conflicts` | not available |
| Restart pods | removed; `kubectl rollout restart` | `--recreate-pods` (deprecated) |
| Dry run | `--dry-run=client` or `--dry-run=server`; bare form deprecated | same, from 3.13 |
| Render and check against the API | `helm template --dry-run=server` (`--validate` deprecated) | `helm template --validate` |
| Resources in `helm status` | always shown | `--show-resources` |
| Releases in every status | default for `helm list` | `helm list --all` |
| Apply method | server-side for new releases; an existing release keeps its method (`helm get metadata` shows `APPLY_METHOD`) | client-side |

## Common Workflows

### Workflow 1: Deploy New Application

```bash
# 1. Add chart repository (if needed)
helm repo add podinfo https://stefanprodan.github.io/podinfo
helm repo update

# 2. Search for chart
helm search repo podinfo

# 3. View default values
helm show values podinfo/podinfo > default-values.yaml

# 4. Create custom values file
cat > my-values.yaml <<EOF
replicaCount: 3
logLevel: warn
service:
  type: LoadBalancer
EOF

# 5. Dry-run to validate
helm install myapp podinfo/podinfo \
  --namespace production \
  --create-namespace \
  --values my-values.yaml \
  --dry-run=server --debug

# 6. Install; uninstall again automatically if it fails
helm install myapp podinfo/podinfo \
  --namespace production \
  --create-namespace \
  --values my-values.yaml \
  --rollback-on-failure \
  --wait \
  --timeout 5m

# 7. Verify deployment
helm status myapp --namespace production
kubectl get pods -n production -l app.kubernetes.io/instance=myapp
```

### Workflow 2: Update Configuration

```bash
# 1. Check current values
# (-o yaml leaves out the "USER-SUPPLIED VALUES:" header line)
helm get values myapp --namespace production -o yaml > current-values.yaml

# 2. Edit current-values.yaml (for example replicaCount: 3 -> 5)

# 3. Upgrade with new values
helm upgrade myapp podinfo/podinfo \
  --namespace production \
  --values current-values.yaml \
  --rollback-on-failure \
  --wait

# 4. Verify upgrade
helm history myapp --namespace production
helm status myapp --namespace production
```

### Workflow 3: Upgrade Chart Version

```bash
# 1. Check available versions
helm search repo podinfo/podinfo --versions | head -10

# 2. Review changelog for breaking changes
helm show readme podinfo/podinfo --version 7.1.0

# 3. Compare the chart defaults of the deployed and the new version
diff <(helm show values podinfo/podinfo --version 7.0.0) \
     <(helm show values podinfo/podinfo --version 7.1.0)

# 4. Upgrade to new version. --reuse-values would also keep the OLD chart's
#    defaults, so values the new chart added are missing
helm upgrade myapp podinfo/podinfo \
  --namespace production \
  --version 7.1.0 \
  --reset-then-reuse-values \
  --rollback-on-failure \
  --wait

# 5. Monitor upgrade
kubectl rollout status deployment -n production -l app.kubernetes.io/instance=myapp

# 6. Verify new version
helm list --namespace production
```

### Workflow 4: Multi-Environment Deployment

```bash
# Directory structure:
# charts/myapp/
# values/
#   ├── common.yaml        # Shared values
#   ├── dev.yaml          # Dev overrides
#   ├── staging.yaml      # Staging overrides
#   └── production.yaml   # Production overrides

# Deploy to dev
helm upgrade --install myapp ./charts/myapp \
  --namespace dev \
  --create-namespace \
  -f values/common.yaml \
  -f values/dev.yaml

# Deploy to staging
helm upgrade --install myapp ./charts/myapp \
  --namespace staging \
  --create-namespace \
  -f values/common.yaml \
  -f values/staging.yaml

# Deploy to production (with approval gate)
helm upgrade --install myapp ./charts/myapp \
  --namespace production \
  --create-namespace \
  -f values/common.yaml \
  -f values/production.yaml \
  --rollback-on-failure \
  --wait \
  --timeout 10m
```

## Best Practices

### Namespace Management
Always specify `--namespace` explicitly:
```bash
helm install myapp ./chart --namespace production
```

### Roll Back on Failure
Use `--rollback-on-failure` for production deployments:
```bash
helm upgrade myapp ./chart --namespace prod --rollback-on-failure --wait
```
Rolls back on failure, which prevents partial deployments.

### Value Management
Use multiple values files for layering:
```bash
helm install myapp ./chart \
  -f values/base.yaml \
  -f values/production.yaml \
  -f values/secrets.yaml
```

Prefer `--values` over many `--set` flags:
```bash
# Prefer: values.yaml
helm install myapp ./chart -f values.yaml

# Avoid: many --set flags
helm install myapp ./chart --set a=1 --set b=2 --set c=3
```

### Version Pinning
Pin chart versions in production:
```bash
helm install myapp podinfo/podinfo --version 7.1.0 --namespace prod
```

### Pre-Deployment Validation
Always dry-run before installing/upgrading:
```bash
# 1. Lint (if local chart)
helm lint ./mychart

# 2. Template to see rendered manifests
helm template myapp ./mychart -f values.yaml

# 3. Dry-run with debug
helm install myapp ./mychart \
  --namespace prod \
  -f values.yaml \
  --dry-run=server --debug

# 4. Actual install
helm install myapp ./mychart \
  --namespace prod \
  -f values.yaml \
  --rollback-on-failure --wait
```

### History Management
Limit revision history:
```bash
helm upgrade myapp ./chart \
  --namespace prod \
  --history-max 5  # Keep only the last 5 revisions (default 10)
```

### Resource Waiting
Use `--wait` for critical deployments:
```bash
helm upgrade myapp ./chart \
  --namespace prod \
  --wait \
  --timeout 5m  # Fail if not ready in 5 minutes
```

### Release Naming
Use consistent, descriptive release names:
```bash
# Environment-specific
helm install myapp-prod ./chart --namespace production
helm install myapp-staging ./chart --namespace staging

# Or: same name, different namespaces
helm install myapp ./chart --namespace production
helm install myapp ./chart --namespace staging
```

## Troubleshooting Common Issues

### Issue: "Release already exists"
```bash
# Check if release exists
helm list --all-namespaces | grep myapp

# If in different namespace, specify correct namespace
helm upgrade myapp ./chart --namespace <correct-namespace>

# "cannot reuse a name that is still in use" also comes from a release
# uninstalled with --keep-history: uninstall it once more, or roll it back
helm list --namespace <namespace> --uninstalled

# If the first install failed, uninstall and reinstall
helm uninstall myapp --namespace <namespace>
helm install myapp ./chart --namespace <namespace>
```

### Issue: Upgrade hangs or times out
```bash
# Increase timeout
helm upgrade myapp ./chart \
  --namespace prod \
  --wait \
  --timeout 15m

# Check pod status manually
kubectl get pods -n prod -l app.kubernetes.io/instance=myapp
kubectl describe pod <pod-name> -n prod

# "another operation (install/upgrade/rollback) is in progress" means the
# release is stuck in pending-*; no upgrade flag clears it. Roll back instead
# (see the helm-release-recovery skill)
```

### Issue: Can't find release
```bash
# Search all namespaces
helm list --all-namespaces | grep myapp

# Check uninstalled releases
helm list --namespace <namespace> --uninstalled

# Check failed releases
helm list --namespace <namespace> --failed
```

### Issue: Wrong values applied
```bash
# Check what values were used
helm get values myapp --namespace prod --all

# Compare with expected values
diff <(helm get values myapp -n prod -o yaml) values.yaml

# Upgrade with correct values
helm upgrade myapp ./chart \
  --namespace prod \
  --reset-values \
  -f correct-values.yaml
```

## Integration with Other Tools

### ArgoCD Integration
When using ArgoCD for GitOps:
- ArgoCD manages Helm releases via Application CRDs
- Use ArgoCD UI/CLI for sync operations instead of `helm upgrade`
- Can still use `helm template` locally for testing
- Use `helm get values/manifest` to inspect deployed resources

### CI/CD Integration
```yaml
# GitHub Actions example
- name: Deploy with Helm
  run: |
    helm upgrade --install myapp ./charts/myapp \
      --namespace ${{ env.NAMESPACE }} \
      --create-namespace \
      -f values/common.yaml \
      -f values/${{ env.ENVIRONMENT }}.yaml \
      --rollback-on-failure \
      --wait \
      --timeout 10m
```

### Kubernetes Context
Name the context on every command instead of switching the current one:
```bash
kubectl config get-contexts -o name

helm install myapp ./chart \
  --kube-context <context-name> \
  --namespace prod
```
