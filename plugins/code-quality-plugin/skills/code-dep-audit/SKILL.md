---
name: code-dep-audit
description: Audit dependencies for security vulnerabilities, outdated packages, and license compliance. Use when checking supply chain security, preparing releases, or responding to CVEs.
args: "[--type <security|outdated|licenses|all>] [--fix]"
argument-hint: --type security to check vulnerabilities, --type outdated for updates
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/scripts/code-dep-audit.sh *), Bash(npm audit *), Bash(npm outdated *), Bash(bun audit *), Bash(bun outdated *), Bash(npx --yes license-checker-rseidelsohn *), Bash(pip-audit *), Bash(uv lock *), Bash(uv tree *), Bash(cargo audit *), Bash(cargo update *), Bash(govulncheck *), Bash(go list *), Read, Grep, Glob, TodoWrite
created: 2026-04-10
modified: 2026-12-28
reviewed: 2026-12-23
---

# /code:dep-audit

Audit project dependencies for vulnerabilities and freshness.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| Checking for known CVEs in dependencies | Setting up security scanning CI → /configure:security |
| Preparing a release and need dep health check | Looking for code-level security issues → /code:antipatterns |
| Responding to a vulnerability advisory | Reviewing code quality → /code:review |
| Auditing license compliance | Configuring dependency management → /configure:package-management |
| Checking which dependencies are outdated | Deciding whether to take on a heavy single-purpose tool at all → design-diy-vs-dependency |

## Context

- Package files: !`find . -maxdepth 1 \( -name "package.json" -o -name "package-lock.json" -o -name "yarn.lock" -o -name "bun.lock" -o -name "bun.lockb" -o -name "pyproject.toml" -o -name "requirements.txt" -o -name "Cargo.toml" -o -name "Cargo.lock" -o -name "go.mod" -o -name "go.sum" \) -type f`

## Parameters

- `--type`: Audit type — `security` (default), `outdated`, `licenses`, or `all`
- `--fix`: Automatically apply safe updates for vulnerable packages

## Execution

Execute this dependency audit workflow:

### Step 1: Gather audit data

Run the extracted audit script — it detects the package ecosystem, dispatches the matching audit tool, and parses severity / outdated / license-denylist counts into a structured rollup:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/code-dep-audit.sh" --home-dir "$HOME"
```

The script runs the audit tool, which sends package names and versions to the package registry or advisory service. It turns off the ways a tool would run code from the project; the tools it prints but does not run need the user's go-ahead.

Parse `STATUS=` and `ISSUES:` from the output:

| Field | Meaning |
|---|---|
| `ECOSYSTEM=`, `AUDIT_TOOL=` | One ecosystem, from the manifest or lockfile in the project root. Run the script again with `--project-dir` for a subproject |
| `AUDIT_COMPLETE=false` | Nothing was audited. `TYPE=tool_missing`: the tool is not installed, suggest `/configure:security`. `TYPE=audit_failed`: run the `AUDIT_TOOL=` command to see why (no lockfile, an unpinned requirement, no network). `TYPE=audit_not_run`: a Python project without `requirements.txt`; auditing it builds it, which runs its code, so ask the user before running the `AUDIT_TOOL=` command. Report this as "not audited", never as zero vulnerabilities |
| `TYPE=audit_partial` | Some requirements were skipped; name them as not audited |
| `VULN_CRITICAL/HIGH/MEDIUM/LOW` | Counts by severity |
| `VULN_UNRATED` | Vulnerabilities from a tool that reports no severity (pip-audit, cargo audit, govulncheck). Look each advisory up before ranking it |
| `OUTDATED_COUNT`, `LICENSE_ISSUES` | A count, or `unknown` when the script did not gather it. For `--type outdated`, `licenses` or `all`, fill an `unknown` with the commands under [Agentic Optimizations](#agentic-optimizations) |

For `requirements.txt` only the listed pins are audited, not what they pull in. A lock-style file that pins every transitive package covers everything.

The license list covers GPL and AGPL, which are a problem in proprietary projects.

### Step 2: Apply fixes (if --fix)

For security vulnerabilities:
1. Apply updates inside the declared version ranges: `npm audit fix`, `bun update <package>`, `cargo update -p <crate>`, `uv lock --upgrade-package <package>`, `go get <module>@<fixed-version>`. For `requirements.txt`, edit the pin. `npm audit fix --force` can install a new major version, so leave it to the user
2. Report which vulnerabilities were fixed and which require manual intervention
3. Run project tests to verify nothing broke

### Step 3: Report results

Print summary:
```
Dependency Audit Report
=======================
Ecosystem: [JS/TS | Python | Rust | Go]

Security:
  Critical: N
  High: N
  Medium: N
  Low: N

Outdated: N packages behind latest
License issues: N flagged

Top actions:
1. [package@version] - critical CVE-XXXX-XXXX
2. [package] - N major versions behind
```

## Post-Actions

- If many vulnerabilities found → suggest `npm audit fix` or equivalent
- If audit tools not configured → suggest `/configure:security`
- If outdated packages found → suggest updating in a separate branch

## Agentic Optimizations

| Context | Command |
|---|---|
| Quick JS audit | `npm audit --json`, or `bun audit --json` with `bun.lock` |
| Python audit | `pip-audit --format json --no-deps --disable-pip -r requirements.txt` (without those two flags it builds the requirements, which can run their code; with no path it audits the active environment, not the project) |
| Rust audit | `cargo audit --json` |
| Go audit | `govulncheck ./...` |
| Outdated check | `npm outdated --json` (exits 1 when anything is outdated), `bun outdated`, `uv tree --outdated --depth 1`, `cargo update --dry-run --verbose`, `go list -m -u all` |
| License check | `npx --yes license-checker-rseidelsohn --summary` |
| CI mode | `npm audit --audit-level=critical --json` |
