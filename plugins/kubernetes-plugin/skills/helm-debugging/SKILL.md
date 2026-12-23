---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: helm-debugging
description: "Debug Helm failures — template errors, dry-run, YAML parse errors, value type errors, resource conflicts. Use when the user mentions Helm errors or template rendering issues."
user-invocable: false
allowed-tools: Bash(helm get *), Bash(helm history *), Bash(helm lint *), Bash(helm list *), Bash(helm show *), Bash(helm status *), Bash(helm template *), Bash(kubectl get *), Bash(kubectl describe *), Bash(kubectl logs *), Bash(kubectl api-resources *), Bash(yq *), Bash(grep *), Bash(diff *), Read, Grep, Glob
---

# Helm Debugging & Troubleshooting

Comprehensive guidance for diagnosing and fixing Helm deployment failures, template errors, and configuration issues.

## When to Use This Skill

| Use this skill when... | Use <sibling> instead when... |
|---|---|
| Diagnosing template render errors, value type errors, or YAML parse failures | Use helm-release-recovery when the release itself is stuck (pending-install/upgrade) and needs rollback |
| Inspecting why a chart deployed but pods are crashing or images won't pull | Use kubectl-debugging when you need an ephemeral container or node-level debug session |
| Running `helm lint`, `helm template`, or `--dry-run` to validate before deploy | Use helm-chart-development when authoring or restructuring a chart from scratch |

## Context Safety (CRITICAL)

**Always specify `--context`** (kubectl) or `--kube-context` (helm) explicitly. The blocks here leave it out for readability; add it to every command that reaches a cluster, because this plugin's hook blocks the ones without it. Never rely on the current context.

```bash
# CORRECT: Explicit context
kubectl --context=prod-cluster get pods -n prod
helm --kube-context=prod-cluster status myapp -n prod

# WRONG: Relying on current context
kubectl get pods -n prod  # Which cluster?
```

This prevents accidental operations on the wrong cluster.

Flags are the Helm 4 names. On Helm 3, write `--atomic` for `--rollback-on-failure` and `--force` for `--force-replace --server-side=false`; the full list is in `helm-release-management` REFERENCE.md, "Helm 3 and Helm 4 flags".

---

## Layered Validation Approach

**ALWAYS follow this progression** for robust deployments:

```bash
# 1. LINT - Static analysis (local charts only)
helm lint ./mychart --strict

# 2. TEMPLATE - Render templates locally
helm template myapp ./mychart \
  --debug \
  --values values.yaml

# 3. DRY-RUN - against the live API (kinds, API versions, ownership;
#    not field types, which only the real apply checks)
helm install myapp ./mychart \
  --namespace prod \
  --values values.yaml \
  --dry-run=server --debug

# 4. INSTALL - Actual deployment
helm install myapp ./mychart \
  --namespace prod \
  --values values.yaml \
  --rollback-on-failure --wait

# 5. TEST - Post-deployment validation (if chart has tests)
helm test myapp --namespace prod --logs
```

## Core Debugging Commands

### Template Rendering & Inspection

```bash
# Render all templates locally
helm template myapp ./mychart \
  --debug \
  --values values.yaml

# Render specific template file
helm template myapp ./mychart \
  --show-only templates/deployment.yaml \
  --values values.yaml

# Print the computed values as well (`helm template --debug` does not)
helm install myapp ./mychart \
  --debug \
  --values values.yaml \
  --dry-run=client

# Validate against Kubernetes API (dry-run)
helm install myapp ./mychart \
  --namespace prod \
  --values values.yaml \
  --dry-run=server \
  --debug
```

### Inspect Deployed Resources

```bash
# Get deployed manifest (actual YAML in cluster)
helm get manifest myapp --namespace prod

# Get deployed values (what was actually used)
helm get values myapp --namespace prod

# Get ALL values (including defaults)
helm get values myapp --namespace prod --all

# Get release status with resources (Helm 3: add --show-resources)
helm status myapp --namespace prod

# Get everything about a release
helm get all myapp --namespace prod
```

### Chart Validation

```bash
# Lint chart structure and templates
helm lint ./mychart

# Lint with strict mode (treats warnings as errors)
helm lint ./mychart --strict

# Lint with specific values
helm lint ./mychart --values values.yaml --strict

# Validate chart against Kubernetes API
helm template myapp ./mychart \
  --dry-run=server --namespace prod
```

### Verbose Debugging

```bash
# Enable Helm debug logging
helm install myapp ./mychart \
  --namespace prod \
  --debug \
  --dry-run=server

# Kubernetes client logging; --v is a hidden flag, levels 0-9
helm status myapp \
  --namespace prod \
  --v=6
```

## Common Failure Scenarios

| Scenario | Symptom | Quick Fix |
|----------|---------|-----------|
| YAML parse error | `error converting YAML to JSON` | Check indentation, use `{{- ... }}` for whitespace chomping |
| Template rendering error | `nil pointer evaluating interface` | Parenthesise the parent: `{{ (.Values.image).tag \| default "latest" }}`. A plain `default` runs too late |
| Value type error | `expected numeric (int or float), got string` (server-side apply) or `cannot unmarshal string into Go` (client-side) | Use `{{ .Values.port \| int }}` in template |
| Resource already exists | `exists and cannot be imported into the current release` | Uninstall the conflicting release, or adopt with `--take-ownership` |
| Image pull failure | `ImagePullBackOff` | Fix image name/tag, create pull secret |
| CRD not found | `no matches for kind` | Install CRDs first: `kubectl apply -f crds/` |
| Timeout | `not ready ... context deadline exceeded` (Helm 4), `timed out waiting for the condition` (Helm 3) | Increase `--timeout`, check readiness probes |
| Hook failure | `failed pre-install` / `pre-upgrade hooks failed` | Delete failed hook job, retry with `--no-hooks` |

For detailed debugging steps, fixes, and examples for each failure scenario, see [REFERENCE.md](REFERENCE.md).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Release status (JSON) | `helm status <release> -n <ns> -o json` |
| All values (JSON) | `helm get values <release> -n <ns> --all -o json` |
| Pod status (compact) | `kubectl get pods -n <ns> -l app.kubernetes.io/instance=<release> -o wide` |
| Events (sorted) | `kubectl get events -n <ns> --sort-by='.lastTimestamp' -o json` |
| Render + validate | `helm template <release> ./chart --debug 2>&1 \| head -100` |

## Related Skills

- **Helm Release Management** - Install, upgrade, uninstall operations
- **Helm Values Management** - Advanced configuration management
- **Helm Release Recovery** - Rollback and recovery strategies
- **Kubernetes Operations** - Managing and debugging K8s resources
- **ArgoCD CLI Login** - GitOps debugging with ArgoCD

## References

- [Helm Debugging Documentation](https://helm.sh/docs/chart_template_guide/debugging/)
- [Helm Troubleshooting Guide](https://helm.sh/docs/faq/troubleshooting/)
- [Kubernetes Debugging](https://kubernetes.io/docs/tasks/debug/)
- [Template Function Reference](https://helm.sh/docs/chart_template_guide/function_list/)
