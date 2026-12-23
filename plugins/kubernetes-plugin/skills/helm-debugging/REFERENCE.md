# Helm Debugging & Troubleshooting - Reference

Detailed reference material for Helm debugging and troubleshooting.

## Common Failure Scenarios - Detailed Steps

### YAML Parse Errors

**Symptom:**
```
Error: YAML parse error on <file>: error converting YAML to JSON
```

**Causes:**
- Template whitespace issues (extra spaces, tabs mixed with spaces)
- Incorrect indentation
- Malformed YAML syntax
- Template rendering issues

**Debugging Steps:**

```bash
# 1. Render template locally to see output
helm template myapp ./mychart --debug 2>&1 | grep -A 10 "error"

# 2. Render specific problematic template
helm template myapp ./mychart \
  --show-only templates/deployment.yaml \
  --debug

# 3. Check for whitespace issues
helm template myapp ./mychart | cat -A  # Shows tabs/spaces

# 4. Validate YAML syntax
helm template myapp ./mychart | yq eval '.' -
```

**Common Fixes:**

```yaml
# WRONG: Inconsistent whitespace
spec:
  containers:
  - name: {{ .Values.name }}
      image: {{ .Values.image }}  # Too much indent

# CORRECT: Consistent 2-space indent
spec:
  containers:
  - name: {{ .Values.name }}
    image: {{ .Values.image }}

# WRONG: Missing whitespace chomping
labels:
{{ toYaml .Values.labels }}  # Adds extra newlines

# CORRECT: Chomp whitespace
labels:
{{- toYaml .Values.labels | nindent 2 }}
```

### Template Rendering Errors

**Symptom:**
```
Error: mychart/templates/deployment.yaml:15:8
  executing "mychart/templates/deployment.yaml" at <.Values.image.tag>:
    nil pointer evaluating interface {}.tag
```

**Debugging Steps:**

```bash
# 1. Check what values are available
helm show values ./mychart

# 2. Verify values being passed (helm template --debug does not print them)
helm install myapp ./mychart \
  --debug \
  --values values.yaml \
  --dry-run=client | grep -A 50 "COMPUTED VALUES"

# 3. Test with minimal values
helm template myapp ./mychart \
  --set foo=test \
  --debug
```

**Common Fixes:**

```yaml
# WRONG: No default or check
image: {{ .Values.image.tag }}  # Fails if .Values.image is nil

# STILL WRONG when image is missing: .tag fails before default runs
image: {{ .Values.image.tag | default "latest" }}

# CORRECT: Parentheses make a missing parent evaluate to nil
image: {{ (.Values.image).tag | default "latest" }}

# CORRECT: Check before accessing
{{- if .Values.image }}
image: {{ .Values.image.tag | default "latest" }}
{{- end }}

# CORRECT: Use required for mandatory values
image: {{ required "image.repository is required" .Values.image.repository }}
```

### Value Type Errors

**Symptom:**
```
# server-side apply (Helm 4 default)
Error: INSTALLATION FAILED: server-side apply failed for object prod/myapp apps/v1, Kind=Deployment: ... .spec.replicas: expected numeric (int or float), got string
# client-side apply (Helm 3)
Error: ... json: cannot unmarshal string into Go struct field ... of type int32
```

A dry run does not catch this one; only the real apply does. A `values.schema.json` in the chart catches it at render time.

**Debugging Steps:**

```bash
# 1. Check value types in rendered output
helm template myapp ./mychart --debug | grep -A 5 "replicaCount"

# 2. Verify values file syntax
yq eval '.replicaCount' values.yaml

# 3. Test with explicit type conversion
helm template myapp ./mychart --set-string name="value"
```

**Common Fixes:**

```yaml
# WRONG: String in values.yaml
replicaCount: "3"  # String

# CORRECT: Number in values.yaml
replicaCount: 3  # Int

# Template: Always convert to correct type
replicas: {{ .Values.replicaCount | int }}
port: {{ .Values.service.port | int }}
enabled: {{ .Values.feature.enabled | ternary "true" "false" }}
```

### Resource Already Exists

**Symptom:**
```
Error: INSTALLATION FAILED: unable to continue with install: ServiceAccount "myapp" in namespace "prod" exists and cannot be imported into the current release: invalid ownership metadata; ...
```

**Debugging Steps:**

```bash
# 1. Check if resource exists
kubectl get <resource-type> <name> -n <namespace>

# 2. Check resource ownership
kubectl get <resource-type> <name> -n <namespace> -o yaml | grep "meta.helm.sh/"

# 3. No output means no release owns it; otherwise look at that release
helm status <release> --namespace <release-namespace>

# 4. Check for stuck releases
helm list --all-namespaces --failed
helm list --all-namespaces --pending
```

**Solutions:**

```bash
# Option 1: Uninstall conflicting release
helm uninstall <release> --namespace <namespace>

# Option 2: Delete specific resource manually
kubectl delete <resource-type> <name> -n <namespace>

# Option 3: Adopt the existing resources (Helm 3.17 and later)
helm install myapp ./mychart --namespace <namespace> --take-ownership

# Before 3.17: set the ownership metadata by hand, then install
kubectl annotate <resource-type> <name> \
  meta.helm.sh/release-name=<release> \
  meta.helm.sh/release-namespace=<namespace> \
  -n <namespace>
kubectl label <resource-type> <name> \
  app.kubernetes.io/managed-by=Helm \
  -n <namespace>
```

### Image Pull Failures

**Symptom:**
```
Pod status: ImagePullBackOff or ErrImagePull
```

**Debugging Steps:**

```bash
# 1. Check pod events
kubectl describe pod <pod-name> -n <namespace>

# 2. Verify image in manifest
helm get manifest myapp -n prod | grep "image:"

# 3. Check image pull secrets
kubectl get secrets -n <namespace>
kubectl get sa default -n <namespace> -o yaml | grep imagePullSecrets

# 4. Test image pull manually
docker pull <image>:<tag>
```

**Solutions:**

```bash
# Option 1: Fix image name/tag in values
helm upgrade myapp ./chart \
  --namespace prod \
  --set image.repository=myregistry.io/myapp \
  --set image.tag=v1.0.0

# Option 2: Create image pull secret
kubectl create secret docker-registry regcred \
  --docker-server=<registry> \
  --docker-username=<user> \
  --docker-password=<pass> \
  --namespace <namespace>
```

### CRD Issues

**Symptom:**
```
Error: ... resource mapping not found for name: "x" namespace: "" from "": no matches for kind "MyCustomResource" in version "mygroup/v1"
ensure CRDs are installed first
```

**Debugging Steps:**

```bash
# 1. Check if CRD exists
kubectl get crds | grep mygroup

# 2. Check CRD version
kubectl get crd mycustomresources.mygroup -o jsonpath='{.spec.versions[*].name}'

# 3. Check API versions supported
kubectl api-resources | grep mygroup

# 4. Verify template uses correct API version
helm template myapp ./chart | grep "apiVersion:"
```

**Solutions:**

```bash
# Option 1: Install CRDs first (if separate chart)
helm install myapp-crds ./crds --namespace prod
helm install myapp ./chart --namespace prod

# Option 2: Apply them by hand. Also the way to UPDATE CRDs: Helm installs
# a chart's crds/ on first install only and never upgrades or deletes them
kubectl apply --server-side -f crds/
```

### Timeout Errors

**Symptom:**
```
# Helm 4
Error: UPGRADE FAILED: resource Deployment/prod/myapp not ready. status: InProgress, message: Available: 0/1
context deadline exceeded
# Helm 3
Error: UPGRADE FAILED: timed out waiting for the condition
```

**Debugging Steps:**

```bash
# 1. Check pod status
kubectl get pods -n <namespace> -l app.kubernetes.io/instance=myapp

# 2. Check pod events and logs
kubectl describe pod <pod-name> -n <namespace>
kubectl logs <pod-name> -n <namespace>

# 3. Check init containers
kubectl logs <pod-name> -n <namespace> -c <init-container-name>
```

**Solutions:**

```bash
# Option 1: Increase timeout
helm upgrade myapp ./chart --namespace prod --timeout 10m --wait

# Option 2: Fix readiness probe
# Adjust in values.yaml or chart templates:
readinessProbe:
  initialDelaySeconds: 30
  periodSeconds: 10
  timeoutSeconds: 5
  failureThreshold: 6

# Option 3: Increase resource limits
resources:
  limits:
    memory: "512Mi"
    cpu: "1000m"
```

### Hook Failures

**Symptom:**
```
# Helm 4
Error: UPGRADE FAILED: ... failed pre-upgrade: resource Job/prod/myapp-migrate not ready ...
# Helm 3
Error: UPGRADE FAILED: pre-upgrade hooks failed: job failed: BackoffLimitExceeded
```

**Debugging Steps:**

```bash
# 1. Get hook definitions, with the names of the hook resources
helm get hooks myapp -n <namespace>

# 2. Check them by name (helm.sh/hook is an annotation, so a
#    `-l helm.sh/hook` selector never matches)
kubectl get jobs,pods -n <namespace>

# 3. Check hook logs
kubectl logs job/<hook-job-name> -n <namespace>
```

**Solutions:**

```bash
# Option 1: Delete failed hook resources
kubectl delete job <hook-job> -n <namespace>
helm upgrade myapp ./chart --namespace prod

# Option 2: Skip hooks temporarily (debugging only)
helm upgrade myapp ./chart --namespace prod --no-hooks

# Option 3: Fix hook in template
annotations:
  "helm.sh/hook": pre-upgrade
  "helm.sh/hook-weight": "0"
  "helm.sh/hook-delete-policy": before-hook-creation,hook-succeeded  # keeps a failed Job for its logs
```

## Debugging Workflow

### Step-by-Step Debugging Process

```bash
# 1. IDENTIFY THE PROBLEM
# Check release status
helm status myapp --namespace prod

# Check release history
helm history myapp --namespace prod

# 2. INSPECT CONFIGURATION
# What values were used?
helm get values myapp --namespace prod --all -o yaml > actual-values.yaml

# What manifests were deployed?
helm get manifest myapp --namespace prod > actual-manifests.yaml

# 3. CHECK KUBERNETES RESOURCES
# Are pods running?
kubectl get pods -n prod -l app.kubernetes.io/instance=myapp

# Any events?
kubectl get events -n prod --sort-by='.lastTimestamp' | tail -20

# Pod details
kubectl describe pod <pod-name> -n prod
kubectl logs <pod-name> -n prod

# 4. VALIDATE LOCALLY
# Re-render templates with same values
helm template myapp ./chart --namespace prod --no-hooks -f actual-values.yaml > local-manifests.yaml

# Compare deployed vs local
diff actual-manifests.yaml local-manifests.yaml

# 5. TEST FIX
# Dry-run with fix
helm upgrade myapp ./chart \
  --namespace prod \
  --set fix.value=true \
  --dry-run=server --debug

# Apply fix
helm upgrade myapp ./chart \
  --namespace prod \
  --set fix.value=true \
  --rollback-on-failure --wait
```

## Best Practices for Debugging

### Enable Debug Output
Use `--debug` to see what's happening:
```bash
helm install myapp ./chart --namespace prod --debug
```

### Dry-Run Everything
Always dry-run before applying changes:
```bash
helm upgrade myapp ./chart -n prod --dry-run=server --debug
```

### Layer Your Validation
Progress through validation layers:
```bash
helm lint ./chart --strict
helm template myapp ./chart -f values.yaml
helm install myapp ./chart -n prod --dry-run=server --debug
helm install myapp ./chart -n prod --rollback-on-failure --wait
```

### Capture State
Save release state before changes:
```bash
helm get values myapp -n prod --all -o yaml > values-before.yaml
helm get manifest myapp -n prod > manifest-before.yaml
kubectl get pods -n prod -o yaml > pods-before.yaml
```

### Roll Back on Failure
Enable automatic rollback once the cause is fixed (it removes the evidence while you are still debugging):
```bash
helm upgrade myapp ./chart -n prod --rollback-on-failure --wait
```

### Check Kubernetes Resources
Inspect deployed resources directly:
```bash
kubectl get all -n prod -l app.kubernetes.io/instance=myapp
kubectl describe pod <pod> -n prod
kubectl logs <pod> -n prod
```

## Debugging Tools & Utilities

### yq - YAML Processor
These use the Go `yq` (mikefarah). The Python `yq` has no `eval` subcommand.
```bash
# Validate YAML syntax
helm template myapp ./chart | yq eval '.' -

# Extract specific values
helm get values myapp -n prod --all -o yaml | yq eval '.image.tag' -

# Pretty print
helm get manifest myapp -n prod | yq eval '.' -
```

### kubectl Plugin: stern
```bash
# Tail logs from multiple pods
stern -n prod myapp

# With timestamps
stern -n prod myapp --timestamps
```

### kubectl Plugin: neat
```bash
# Clean kubectl output (remove clutter)
kubectl get pod <pod> -n prod -o yaml | kubectl neat
```

### k9s - Kubernetes CLI
```bash
# Interactive cluster management
k9s -n prod

# Features:
# - Live resource updates
# - Log viewing
# - Resource editing
# - Port forwarding
```

## Integration with Other Tools

### ArgoCD Debugging
```bash
# When managed by ArgoCD:

# 1. Check ArgoCD Application status
argocd app get <app-name>

# 2. Still use helm for inspection
helm get values <release> -n <namespace> --all
helm get manifest <release> -n <namespace>

# 3. What would a sync change? (diff exits 1 when there are differences)
argocd app diff <app-name>
argocd app sync <app-name> --dry-run
```

### CI/CD Debugging
```yaml
# Add debugging to pipeline
- name: Debug Helm Install
  run: |
    set -x  # Enable bash debugging
    helm template myapp ./chart \
      -f values.yaml \
      --debug
    helm install myapp ./chart \
      --namespace prod \
      --dry-run=server \
      --debug
  continue-on-error: true  # Don't fail pipeline

- name: Capture State on Failure
  if: failure()
  run: |
    helm list --all-namespaces
    kubectl get all -n prod
    kubectl describe pods -n prod
    kubectl logs -n prod -l app.kubernetes.io/instance=myapp --all-containers --tail=100
```
