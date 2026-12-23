---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: helm-release-recovery
description: "Recover from failed Helm deployments — rollback, fix stuck states (pending-install/upgrade), atomic deployments. Use when the user mentions rollback, failed Helm upgrade, or stuck releases."
user-invocable: false
allowed-tools: Bash(helm rollback *), Bash(helm history *), Bash(helm status *), Bash(helm get *), Bash(helm list *), Bash(kubectl get *), Bash(kubectl diff *), Bash(stern *), Bash(diff *), Read, Grep, Glob
---

# Helm Release Recovery

Comprehensive guidance for recovering from failed Helm deployments, rolling back releases, and managing stuck or corrupted release states.

## When to Use This Skill

| Use this skill when... | Use <sibling> instead when... |
|---|---|
| Rolling back a failed `helm upgrade` or restoring a previous revision | Use helm-release-management for normal install/upgrade/uninstall flows that aren't broken |
| Releasing a stuck `pending-install` or `pending-upgrade` state | Use helm-debugging when the underlying template, values, or rendered manifest is the actual root cause |
| Cleaning up corrupted release secrets or partial deployments | Use kubectl-debugging when recovery requires inspecting individual pods or nodes |

## Core Recovery Operations

Examples leave out `--kube-context` for readability. Add `--kube-context <name>` to every `helm` command that reaches a cluster (and `--context` to `kubectl`); this plugin's hook blocks the ones without it.

Flags are the Helm 4 names. On Helm 3, write `--atomic` for `--rollback-on-failure` and `--force` for `--force-replace --server-side=false`; the full list is in `helm-release-management` REFERENCE.md, "Helm 3 and Helm 4 flags".

### Rollback to Previous Revision

```bash
# Rollback to the previous revision number, even if that one failed.
# After several failed upgrades, name the good revision instead
helm rollback <release> --namespace <namespace>

# Rollback to specific revision number
helm rollback <release> 3 --namespace <namespace>

# Wait for the rolled-back resources, and clean up if the rollback fails
helm rollback <release> \
  --namespace <namespace> \
  --wait \
  --timeout 5m \
  --cleanup-on-fail

# Rollback without running the chart's rollback hooks
helm rollback <release> \
  --namespace <namespace> \
  --no-hooks
```

**Key Flags:**
- `--wait` - Wait for resources to be ready
- `--timeout` - Maximum time to wait (default 5m)
- `--cleanup-on-fail` - Delete new resources on failed rollback
- `--no-hooks` - Skip running rollback hooks
- `--force-replace --server-side=false` - Replace resources instead of patching them. Without `--server-side=false`, a release that uses server-side apply fails with `cannot use server-side apply and force replace together`

### View Release History

```bash
# View all revisions
helm history <release> --namespace <namespace>

# View detailed history (YAML format)
helm history <release> \
  --namespace <namespace> \
  --output yaml

# Limit number of revisions shown
helm history <release> \
  --namespace <namespace> \
  --max 10
```

**History Output Fields:**
- REVISION: Sequential version number
- UPDATED: Timestamp of deployment
- STATUS: deployed, superseded, failed, uninstalled, pending-install, pending-upgrade, pending-rollback
- CHART: Chart name and version
- APP VERSION: Application version
- DESCRIPTION: What happened (Install complete, Upgrade complete, Rollback to X)

### Check Release Status

```bash
# Check current release status, with its resources
helm status <release> --namespace <namespace>

# Get status of specific revision
helm status <release> \
  --namespace <namespace> \
  --revision 5
```

## Common Recovery Scenarios

### Scenario 1: Recent Deploy Failed - Simple Rollback

**Symptoms:**
- Recent upgrade/install failed
- Application not working after deployment
- Want to restore previous working version

**Recovery Steps:**

```bash
# 1. Check release status
helm status myapp --namespace production

# 2. View history to identify good revision
helm history myapp --namespace production

# Output example:
# REVISION  STATUS      CHART        DESCRIPTION
# 1         superseded  myapp-1.0.0  Install complete
# 2         deployed    myapp-1.1.0  Upgrade complete
# 3         failed      myapp-1.2.0  Upgrade "myapp" failed: ...

# 3. Rollback to previous working revision (2)
helm rollback myapp 2 \
  --namespace production \
  --wait \
  --timeout 5m

# 4. Verify rollback
helm history myapp --namespace production

# 5. Verify application health
kubectl get pods -n production -l app.kubernetes.io/instance=myapp
helm status myapp --namespace production
```

### Scenario 2: Stuck Release (pending-install/pending-upgrade)

**Symptoms:**
```bash
helm list -n production
# NAME   STATUS          CHART
# myapp  pending-upgrade myapp-1.0.0
```

**Recovery Steps:**

```bash
# 0. Make sure no helm process (CI job, another terminal) is still running
#    the operation. The state clears by itself if it is.

# 1. Check what's actually deployed
kubectl get all -n production -l app.kubernetes.io/instance=myapp

# 2. Check release history
helm history myapp --namespace production

# pending-upgrade or pending-rollback: roll back to a good revision.
# This is what clears the state. Every `helm upgrade`, with or without
# force flags, is refused with "another operation (install/upgrade/rollback)
# is in progress".
helm rollback myapp <previous-working-revision> \
  --namespace production \
  --wait

# pending-install at revision 1: there is nothing to roll back to
# ("release has no 0 version"), so uninstall and install again
helm uninstall myapp --namespace production
helm install myapp ./chart --namespace production --rollback-on-failure

# 3. Verify recovery
helm status myapp --namespace production
```

Do not pass `--keep-history` before reinstalling: the name stays taken and `helm install` fails with `cannot reuse a name that is still in use`.

For additional recovery scenarios (partial deployments, corrupted history, failed rollbacks, cascading failures), history management, automatic rollback on failure, recovery best practices, troubleshooting, and CI/CD integration, see [REFERENCE.md](REFERENCE.md).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Release history (JSON) | `helm history <release> -n <ns> --output json` |
| Release status (JSON) | `helm status <release> -n <ns> -o json` |
| Revision values (JSON) | `helm get values <release> -n <ns> --revision <N> -o json` |
| Pod status (compact) | `kubectl get pods -n <ns> -l app.kubernetes.io/instance=<release> -o wide` |
| Helm secrets (list) | `kubectl get secrets -n <ns> -l owner=helm,name=<release> -o json` |

## Related Skills

- **Helm Release Management** - Install, upgrade operations
- **Helm Debugging** - Troubleshooting deployment failures
- **Helm Values Management** - Managing configuration
- **Kubernetes Operations** - Managing deployed resources

## References

- [Helm Rollback Documentation](https://helm.sh/docs/helm/helm_rollback/)
- [Helm Release Management](https://helm.sh/docs/topics/advanced/#managing-a-release)
- [Helm History Documentation](https://helm.sh/docs/helm/helm_history/)
- [Helm Storage Backends](https://helm.sh/docs/topics/advanced/#storage-backends)
