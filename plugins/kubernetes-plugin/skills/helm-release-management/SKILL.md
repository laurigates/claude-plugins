---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: helm-release-management
description: "Manage Helm releases — install, upgrade, uninstall, list, inspect, history. Use when the user mentions deploying Helm charts, upgrading releases, or managing Kubernetes deployments."
user-invocable: false
allowed-tools: Bash(helm install *), Bash(helm upgrade *), Bash(helm list *), Bash(helm status *), Bash(helm history *), Bash(helm get *), Bash(helm show *), Bash(helm template *), Bash(helm lint *), Bash(helm repo add *), Bash(helm repo update *), Bash(helm search *), Bash(kubectl get *), Bash(kubectl describe *), Bash(kubectl rollout status *), Bash(helm version *), Read, Grep, Glob
---

# Helm Release Management

Comprehensive guidance for day-to-day Helm release operations including installation, upgrades, uninstallation, and release tracking.

## When to Use This Skill

| Use this skill when... | Use <sibling> instead when... |
|---|---|
| Running `helm install`, `helm upgrade`, `helm uninstall`, or listing releases | Use helm-release-recovery when an upgrade has failed and needs rollback or stuck-state recovery |
| Checking release status, history, or rolling out a new chart version | Use helm-values-management when the focus is configuring values across environments |
| Promoting an existing chart from staging to production | Use helm-chart-development when authoring the chart that will be installed |

## Core Release Operations

Examples leave out `--kube-context` for readability. Add `--kube-context <name>` to every `helm` command that reaches a cluster (and `--context` to `kubectl`); this plugin's hook blocks the ones without it.

### Install New Release

```bash
# Basic install
helm install <release-name> <chart> --namespace <namespace> --create-namespace

# Install with custom values
helm install myapp podinfo/podinfo \
  --namespace production \
  --create-namespace \
  --values values.yaml \
  --set replicaCount=3

# Uninstall again automatically if the install fails
helm install myapp ./mychart \
  --namespace staging \
  --rollback-on-failure \
  --timeout 5m \
  --wait

# Install from repository with specific version
helm install myapp podinfo/podinfo \
  --namespace staging \
  --version 7.0.0 \
  --values values.yaml

# Dry-run before actual install
helm install myapp ./chart \
  --namespace prod \
  --dry-run=server \
  --debug
```

**Key Flags:**
- `--namespace` - Target namespace (ALWAYS specify explicitly)
- `--create-namespace` - Create namespace if it doesn't exist
- `--values` / `-f` - Specify values file(s)
- `--set` - Override individual values
- `--rollback-on-failure` - Undo automatically on failure: a failed install is uninstalled, a failed upgrade is rolled back (RECOMMENDED). Turns `--wait` on
- `--wait` - Wait for resources to be ready
- `--timeout` - Maximum time to wait (default 5m)
- `--dry-run=server --debug` - Preview without installing; `=server` also checks against the live API, `=client` does not contact the cluster. A bare `--dry-run` is deprecated in Helm 4

### Upgrade Existing Release

```bash
# Basic upgrade with new values
helm upgrade myapp ./mychart \
  --namespace production \
  --values values.yaml

# Upgrade with value overrides
helm upgrade myapp podinfo/podinfo \
  --namespace prod \
  --reuse-values \
  --set replicaCount=5

# Upgrade with new chart version
helm upgrade myapp podinfo/podinfo \
  --namespace staging \
  --version 7.1.0 \
  --rollback-on-failure \
  --wait

# Install if not exists, upgrade if exists
helm upgrade --install myapp ./chart \
  --namespace staging \
  --create-namespace \
  --values values.yaml

# Replace resources instead of patching them (last resort; can cause downtime)
helm upgrade myapp ./chart \
  --namespace prod \
  --force-replace \
  --server-side=false

# Restart pods without changing the release
kubectl rollout restart deployment/<name> -n prod
```

**Key Flags:**
- `--reuse-values` - Reuse the last release's values, merge with new. An upgrade with no value flags reuses them anyway; one with any `-f` or `--set` drops them unless you pass this
- `--reset-values` - Reset to chart defaults, ignore existing
- `--install` - Install if release doesn't exist
- `--force-replace` - Replace resources instead of patching. Needs `--server-side=false` when the release uses server-side apply (the default for releases created by Helm 4); without it the upgrade fails with `cannot use server-side apply and force replace together`
- `--force-conflicts` - Take over fields that another manager owns, under server-side apply
- `--reset-then-reuse-values` - Take the new chart's defaults, then re-apply the last release's values
- `--cleanup-on-fail` - Delete new resources on failed upgrade

For which value wins when several sources set it, see `helm-values-management`.

### Uninstall Release

```bash
# Basic uninstall
helm uninstall myapp --namespace production

# Uninstall but keep history (allows rollback)
helm uninstall myapp \
  --namespace staging \
  --keep-history

# Uninstall with timeout
helm uninstall myapp \
  --namespace prod \
  --timeout 10m \
  --wait
```

### List Releases

```bash
# List releases in namespace
helm list --namespace production

# List all releases across all namespaces
helm list --all-namespaces

# List with additional details
helm list \
  --all-namespaces \
  --output yaml \
  --max 50

# List only uninstalled releases (kept with --keep-history)
helm list --namespace staging --uninstalled

# Filter releases by name pattern
helm list --filter '^my.*' --namespace prod
```

**Key Flags:**
- `--all-namespaces` / `-A` - List releases across all namespaces
- `--uninstalled` - Show uninstalled releases
- `--failed` - Show only failed releases
- `--pending` - Show pending releases
- With no status flag, Helm 4 lists every status. Helm 3 lists only deployed and failed ones; add `--all` there (Helm 4 removed the flag)
- `--filter` - Filter by release name (regex)

## Release Information & History

### Check Release Status

```bash
# Get release status
helm status myapp --namespace production

# The output includes the deployed resources (Helm 3 needs --show-resources)
```

### View Release History

```bash
# View revision history
helm history myapp --namespace production

# View detailed history
helm history myapp \
  --namespace prod \
  --output yaml \
  --max 10
```

### Inspect Release

```bash
# Get deployed manifest
helm get manifest myapp --namespace production

# Get deployed values
helm get values myapp --namespace production

# Get all values (including defaults)
helm get values myapp --namespace prod --all

# Get release metadata
helm get metadata myapp --namespace production

# Get release notes
helm get notes myapp --namespace production

# Get everything
helm get all myapp --namespace production
```

For common workflows (deploy new application, update configuration, upgrade chart version, multi-environment deployment), best practices, troubleshooting, and integration with other tools, see [REFERENCE.md](REFERENCE.md).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| List releases (structured) | `helm list -n <ns> -o json` |
| Release history (structured) | `helm history <release> -n <ns> --output json` |
| Release status (structured) | `helm status <release> -n <ns> -o json` |
| Values (structured) | `helm get values <release> -n <ns> -o json` |
| Failed releases | `helm list -n <ns> --failed -o json` |

## Related Skills

- **Helm Debugging** - Troubleshooting failed deployments
- **Helm Values Management** - Advanced values configuration
- **Helm Release Recovery** - Rollback and recovery strategies
- **ArgoCD CLI Login** - GitOps integration with ArgoCD
- **Kubernetes Operations** - Managing deployed resources

## References

- [Helm Install Documentation](https://helm.sh/docs/helm/helm_install/)
- [Helm Upgrade Documentation](https://helm.sh/docs/helm/helm_upgrade/)
- [Helm Best Practices](https://helm.sh/docs/chart_best_practices/)
- [Helm Values Documentation](https://helm.sh/docs/chart_template_guide/values_files/)
