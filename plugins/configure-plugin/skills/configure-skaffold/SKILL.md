---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
description: "Skaffold for Kubernetes: port forwarding, dotenvx hooks, API version. Use when fixing 0.0.0.0 binding, adding secret generation hooks, or creating skaffold.yaml."
allowed-tools: Glob, Grep, Read, Write, Edit, AskUserQuestion, TodoWrite, WebSearch, WebFetch
args: "[--check-only] [--fix]"
argument-hint: "[--check-only] [--fix]"
name: configure-skaffold
---

# /configure:skaffold

Check and configure Skaffold against project standards.

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Checking Skaffold configuration compliance for a Kubernetes project | Project has no k8s/ or helm/ directories (Skaffold is not applicable) |
| Fixing port forwarding security issues (binding to 0.0.0.0) | Managing Kubernetes manifests or Helm charts directly |
| Adding dotenvx hooks for secret generation in Skaffold | Configuring container builds without Kubernetes (use `/configure:dockerfile`) |
| Upgrading Skaffold API version to latest | Debugging Skaffold runtime errors (use `agents-plugin:debug` agent) |
| Creating a standard skaffold.yaml from template | Setting up a non-Skaffold local dev workflow (e.g., Docker Compose) |

## Context

- K8s/Helm directories: !`find . -maxdepth 1 -type d \( -name 'k8s' -o -name 'helm' \)`
- Skaffold config: !`find . -maxdepth 1 -name 'skaffold.yaml'`
- Skaffold API version: !`find . -maxdepth 1 -name 'skaffold.yaml' -exec grep -m1 apiVersion {} +`
- Port forward config: !`find . -maxdepth 1 -name 'skaffold.yaml' -exec grep -n 'address:' {} +`
- Profiles defined: !`find . -maxdepth 1 -name 'skaffold.yaml' -exec grep -m10 'name:' {} +`
- Generate-secrets script: !`find . -maxdepth 2 -path './scripts/generate-secrets.sh'`
- Dotenvx available: !`dotenvx --version`
- Project standards: !`find . -maxdepth 1 -name '.project-standards.yaml' -type f`

**Skills referenced**: `container-plugin:container-development`, `container-plugin:skaffold-orbstack`; Skaffold standards tables live in [REFERENCE.md](REFERENCE.md)

**Applicability**: Only for projects with Kubernetes deployment (k8s/, helm/ directories)

## Parameters

Parse these from `$ARGUMENTS`:

| Flag | Description |
|------|-------------|
| `--check-only` | Report status without offering fixes |
| `--fix` | Apply fixes automatically |

## Version Checking

**CRITICAL**: Before configuring Skaffold, verify latest versions:

1. **Skaffold**: Check [skaffold.dev](https://skaffold.dev/) or [GitHub releases](https://github.com/GoogleContainerTools/skaffold/releases)
2. **API version**: use the newest one the installed Skaffold supports, the last line of `skaffold schema list` (`skaffold/v4beta14` in v2.26.0). An older binary refuses a newer version
3. **dotenvx**: Check [dotenvx.com](https://dotenvx.com/) for latest patterns

Use WebSearch or WebFetch to verify current Skaffold version and API version.

## Execution

Execute this Skaffold compliance check:

### Step 1: Check applicability

Check for `k8s/` or `helm/` directories. If neither is found, report "SKIP: Skaffold not applicable (no Kubernetes manifests)" and stop. If found, proceed to check for `skaffold.yaml`.

### Step 2: Parse configuration

Read `skaffold.yaml` and extract:
- API version
- Build configuration (local.push, useBuildkit)
- Deploy configuration (kubeContext, statusCheck)
- Port forwarding (addresses)
- Profiles defined
- Hooks (dotenvx integration)

### Step 3: Analyze compliance

Check each setting against these standards:

| Check | Standard | Severity |
|-------|----------|----------|
| API version | Newest in `skaffold schema list` (`skaffold/v4beta14`) | WARN if older |
| local.push | `false` | FAIL if true |
| portForward.address | `127.0.0.1` | FAIL if `0.0.0.0`, WARN if missing |
| useBuildkit | `true` | WARN if false |
| kubeContext | `orbstack` | INFO (recommended for local dev) |
| dotenvx hooks | `manifests.hooks.before` | INFO (recommended for secrets) |

**Security-critical**: Port forwarding MUST bind to localhost only. Never allow `0.0.0.0`. A missing `address` already defaults to `127.0.0.1`; write it out so a later edit to it shows in review.

**Recommended settings**:
- `db-only` or `services-only` profile for local dev workflow
- `statusCheck: true` with reasonable deadline (180s for init containers)
- `tolerateFailuresUntilDeadline: true` for graceful pod initialization
- JSON log parsing for structured application logs
- dotenvx hooks for secrets generation from .env files

### Step 4: Report results

Print a compliance report with:
- Skaffold file location and API version
- Each configuration check result (PASS/WARN/FAIL)
- Profiles found
- Scripts status (generate-secrets.sh)
- Overall compliance status

If `--check-only`, stop here.

### Step 5: Apply fixes (if --fix or user confirms)

1. **Missing skaffold.yaml**: Create from standard template in [REFERENCE.md](REFERENCE.md)
2. **Security issues**: Fix port forwarding addresses to `127.0.0.1`
3. **Missing profiles**: Add `db-only` profile template
4. **Outdated API**: Run `skaffold fix --output <new-file>`; it migrates the fields along with `apiVersion` but drops comments, so port its changes into `skaffold.yaml` rather than using `--overwrite`
5. **Missing dotenvx hooks**: Add secrets generation hook
6. **Missing scripts**: Create `scripts/generate-secrets.sh` from template in [REFERENCE.md](REFERENCE.md)
7. **Missing kubeContext**: Add `orbstack` for local development

### Step 6: Update standards tracking

Update `.project-standards.yaml`:

```yaml
components:
  skaffold: "2025.1"
checked:
  skaffold: "[YYYY-MM-DD]"
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick compliance check | `/configure:skaffold --check-only` |
| Auto-fix all issues | `/configure:skaffold --fix` |
| Check API version | `head -5 skaffold.yaml \| grep apiVersion` |
| Check port forwarding security | `grep -nE '^ *address:' skaffold.yaml` |
| List profiles | `yq '.profiles[].name' skaffold.yaml` |
| Validate and see what a profile resolves to | `skaffold diagnose --yaml-only -p db-only` |

## Security Note

Port forwarding with `address: 0.0.0.0` exposes services to the network. This is a **FAIL** condition that should always be fixed.

For the standard Skaffold template, dotenvx integration patterns, and generate-secrets script template, see [REFERENCE.md](REFERENCE.md).

## See Also

- `/configure:dockerfile` - Container configuration
- `/configure:all` - Run all compliance checks
- [REFERENCE.md](REFERENCE.md) - Skaffold standards, templates, and dotenvx patterns
