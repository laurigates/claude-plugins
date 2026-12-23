# configure-security Reference

## Standards Tracking (`.project-standards.yaml`)

Record the configured security components so `/configure:status` and
`/configure:all` can track coverage:

```yaml
components:
  security: "2025.1"
  security_dependency_audit: true
  security_sast: true
  security_secret_detection: true
  security_policy: true
  # Record whichever dependency-update bot the repo actually runs. Renovate and
  # Dependabot are alternatives, never both (#2495) — set one, not the pair.
  security_dependabot: true    # or: security_renovate: true
```

## Compliance Report Format

```
Security Scanning Compliance Report
====================================
Project: [name]
Languages: [TypeScript, Python]

Dependency Automation:
  Update bot              Renovate                   [RENOVATE | DEPENDABOT | NONE]
  npm audit               configured                 [CONFIGURED | MISSING]
  Dependency review       .github/workflows/         [CONFIGURED | MISSING]
  Audit scripts           package.json               [CONFIGURED | MISSING]
  Auto-merge              configured                 [OPTIONAL | MISSING]

SAST Scanning:
  CodeQL workflow         .github/workflows/         [CONFIGURED | MISSING]
  CodeQL languages        javascript, python         [CONFIGURED | INCOMPLETE]
  Semgrep                 configured                 [OPTIONAL | MISSING]
  Bandit (Python)         configured                 [CONFIGURED | MISSING]

Secret Detection:
  Gitleaks                .gitleaks.toml             [CONFIGURED | INERT | MISSING]
  Pre-commit hook         .pre-commit-config.yaml    [CONFIGURED | MISSING]
  TruffleHog              .github/workflows/         [OPTIONAL | MISSING]
  Git history scanned     clean                      [CLEAN | SECRETS FOUND]

Security Policies:
  SECURITY.md             exists                     [EXISTS | MISSING]
  Security advisories     enabled                    [ENABLED | DISABLED]
  Private vulnerability   enabled                    [ENABLED | DISABLED]

Overall: [X issues found]

Recommendations:
  - Enable a dependency-update bot (Renovate or Dependabot) — omit this line when one already runs
  - Add CodeQL workflow for SAST scanning
  - Scan git history for leaked secrets
  - Create SECURITY.md for responsible disclosure
```

## Dependency Automation Templates

> **Apply the update-bot template only when the repo has neither bot** — i.e.
> when the detection script reports `DEPENDENCY_AUTOMATION=false`. Renovate and
> Dependabot both open update PRs and both rewrite lockfiles, so installing the
> second one on top of an incumbent makes them race each other (#2495). When
> `RENOVATE=true`, configure the audit scripts and dependency-review workflow
> below and leave the update bot as it is.

### npm Audit Scripts (package.json)

```json
{
  "scripts": {
    "audit": "npm audit --audit-level=moderate",
    "audit:fix": "npm audit fix",
    "audit:production": "npm audit --omit=dev --audit-level=moderate"
  }
}
```

In a bun project use `bun audit --audit-level=moderate` and `bun audit --prod`:
`npm audit` needs a `package-lock.json`.

### Dependabot Config (`.github/dependabot.yml`)

Use this **only** when the repo runs no update bot yet. A repo already on
Renovate needs no change here.

```yaml
version: 2
updates:
  - package-ecosystem: "npm"  # "bun" for bun.lock, "uv" for uv.lock, "cargo", "gomod"
    directory: "/"
    schedule:
      interval: "weekly"
    open-pull-requests-limit: 10
    labels:
      - "dependencies"
      - "automated"
    ignore:
      # Ignore major version updates for now
      - dependency-name: "*"
        update-types: ["version-update:semver-major"]
    groups:
      # Group patch updates together
      patch:
        patterns:
          - "*"
        update-types:
          - "patch"
      # Group minor updates together
      minor:
        patterns:
          - "*"
        update-types:
          - "minor"

  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
    labels:
      - "dependencies"
      - "github-actions"
```

### Dependency Review Workflow (`.github/workflows/dependency-review.yml`)

```yaml
name: Dependency Review
on: [pull_request]

permissions:
  contents: read

jobs:
  dependency-review:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout code
        uses: actions/checkout@v7.0.1

      - name: Dependency Review
        uses: actions/dependency-review-action@v5
        with:
          fail-on-severity: moderate
          allow-licenses: MIT, Apache-2.0, BSD-3-Clause, ISC
```

The action needs the dependency graph, and on a private repository GitHub code
security; without them the job fails. `allow-licenses` fails a pull request that
adds a dependency under any other license, so fill it from the licenses the
project already uses, or drop the line.

### Python pip-audit

Install: `uv add --group dev pip-audit`

Audit script (`scripts/audit-dependencies.sh`):
```bash
#!/bin/bash
set -euo pipefail
uv run pip-audit --desc
```

Leave out `--fix`: it upgrades packages in the virtual environment, not in
`uv.lock`, so the next sync brings the vulnerable version back. Upgrade with
`uv lock --upgrade-package <name>`.

### Rust cargo-audit

Install: `cargo install cargo-audit --locked`

Configuration (`.cargo/audit.toml`):
```toml
[advisories]
ignore = []  # advisory IDs, each with a comment saying why
informational_warnings = ["unmaintained", "unsound"]

[output]
deny = ["warnings"]
```

Every key is optional, and cargo-audit refuses a file with a key it does not
know. The advisory database location is `path` / `url` under `[database]`.

## SAST Templates

### CodeQL Workflow (`.github/workflows/codeql.yml`)

```yaml
name: CodeQL

on:
  push:
    branches: [ main, develop ]
  pull_request:
    branches: [ main ]
  schedule:
    - cron: '0 0 * * 1'  # Weekly on Monday

permissions:
  security-events: write
  contents: read
  actions: read

jobs:
  analyze:
    name: Analyze
    runs-on: ubuntu-latest

    strategy:
      fail-fast: false
      matrix:
        language: [ 'javascript', 'python' ]  # Adjust for your languages
        # CodeQL supports: actions, c-cpp, csharp, go, java-kotlin, javascript-typescript, python, ruby, rust, swift

    steps:
      - name: Checkout repository
        uses: actions/checkout@v7.0.1

      - name: Initialize CodeQL
        uses: github/codeql-action/init@v4.39.7
        with:
          languages: ${{ matrix.language }}
          queries: +security-extended,security-and-quality

      - name: Autobuild
        uses: github/codeql-action/autobuild@v4.39.7

      - name: Perform CodeQL Analysis
        uses: github/codeql-action/analyze@v4.39.7
        with:
          category: "/language:${{ matrix.language }}"
```

### Python Bandit Configuration

Install: `uv add --group dev bandit`

Configuration (`pyproject.toml`):
```toml
[tool.bandit]
exclude_dirs = ["tests", ".venv", "migrations"]
skips = ["B101"]  # assert_used
```

Run: `uv run bandit -c pyproject.toml -r src/ -f json -o bandit-report.json`

Bandit reads no config file unless `-c` names it (the `[tool.bandit]` table in
`pyproject.toml` included), and it exits 1 when it finds an issue. Every built-in
test runs by default, so list only `skips`; a `tests` list would have to be
extended for each new check. In a pre-commit hook, pass the same
`-c pyproject.toml` in `args`.

## Secret Detection Templates

### Gitleaks Pre-commit Hook

Add to `.pre-commit-config.yaml`:
```yaml
repos:
  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.30.1
    hooks:
      - id: gitleaks
```

### TruffleHog Workflow (`.github/workflows/trufflehog.yml`)

```yaml
name: TruffleHog

on:
  push:
    branches: [ main ]
  pull_request:
    branches: [ main ]

jobs:
  scan:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout code
        uses: actions/checkout@v7.0.1
        with:
          fetch-depth: 0  # Full history for scanning

      # No base/head: the action picks the range from the event. With base set to
      # the default branch, a push to that branch fails with "BASE and HEAD
      # commits are the same".
      - name: TruffleHog OSS
        uses: trufflesecurity/trufflehog@v3.101.0
        with:
          extra_args: --results=verified
```

### Gitleaks Configuration (`.gitleaks.toml`)

Keep the `[extend]` block. Without it, or a `[[rules]]` table, gitleaks loads zero
rules and reports no leaks on every scan; the detection script reports that as
`GITLEAKS_RULES=none` (INERT in the compliance report).

```toml
title = "Gitleaks Configuration"

[extend]
useDefault = true

[allowlist]
description = "Allowlist for false positives"
paths = [
    '''test/fixtures/.*''',
    '''.*\.test\.(ts|js)$'''
]

regexes = [
    '''example\.com''',
    '''localhost''',
]
```

### Gitleaks Workflow (`.github/workflows/gitleaks.yml`)

```yaml
name: Gitleaks

on: [push, pull_request]

jobs:
  scan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7.0.1
        with:
          fetch-depth: 0

      - name: Gitleaks
        uses: gitleaks/gitleaks-action@v3
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          GITLEAKS_LICENSE: ${{ secrets.GITLEAKS_LICENSE }}  # required for organization repos
```

## SECURITY.md Template

```markdown
# Security Policy

## Supported Versions

We actively support the following versions with security updates:

| Version | Supported          |
| ------- | ------------------ |
| 1.x     | :white_check_mark: |
| < 1.0   | :x:                |

## Reporting a Vulnerability

We take the security of our project seriously. If you believe you've found a security vulnerability, please report it to us as described below.

**Please do not report security vulnerabilities through public GitHub issues.**

### Reporting Process

1. **Email**: Send details to security@example.com
2. **Expected Response**: Within 48 hours
3. **Disclosure**: Coordinated disclosure after fix

### Information to Include

- Type of vulnerability
- Full paths of source file(s) affected
- Location of affected source code (tag/branch/commit)
- Step-by-step instructions to reproduce
- Proof-of-concept or exploit code (if possible)
- Impact of the vulnerability

### What to Expect

- Confirmation of receipt within 48 hours
- Regular updates on progress
- Credit in security advisory (if desired)
- Coordinated disclosure timeline

## Security Best Practices

### For Users

- Keep dependencies up to date
- Use secrets management (never commit secrets)
- Enable 2FA on accounts
- Review security advisories

### For Contributors

- Run `npm audit` before submitting PRs
- Never commit secrets or credentials
- Use environment variables for configuration
- Follow secure coding guidelines

## Automated Security

This project uses:

- **Renovate** *or* **Dependabot**: Automated dependency updates (name the one this repo runs)
- **CodeQL**: Static application security testing
- **Gitleaks**: Pre-commit secret scanning
- **TruffleHog**: Git history secret scanning

## Security Advisories

Security advisories are published through:
- GitHub Security Advisories
- Project release notes
- Security mailing list (if applicable)

## Contact

- **Security Email**: security@example.com
- **Encryption Key**: [Link to PGP key if applicable]
```

## CI Security Workflow (`.github/workflows/security.yml`)

One workflow in place of the separate `codeql.yml` and `trufflehog.yml`. Leave out
each job whose standalone workflow exists, or the same scan runs twice.

```yaml
name: Security Scan

on:
  push:
    branches: [ main ]
  pull_request:
    branches: [ main ]
  schedule:
    - cron: '0 0 * * 1'  # Weekly on Monday

permissions:
  contents: read
  security-events: write

jobs:
  dependency-audit:
    name: Dependency Audit
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7.0.1

      - name: Setup Node
        uses: actions/setup-node@v7.2.0
        with:
          node-version: '26'

      - name: npm audit
        run: npm audit --audit-level=moderate
        continue-on-error: true

  secret-scan:
    name: Secret Scanning
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7.0.1
        with:
          fetch-depth: 0

      - name: TruffleHog
        uses: trufflesecurity/trufflehog@v3.101.0
        with:
          extra_args: --results=verified

  sast-scan:
    name: SAST Scan
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7.0.1

      - name: Initialize CodeQL
        uses: github/codeql-action/init@v4.39.7
        with:
          languages: javascript, python

      - name: Autobuild
        uses: github/codeql-action/autobuild@v4.39.7

      - name: Perform CodeQL Analysis
        uses: github/codeql-action/analyze@v4.39.7
```

## Results Report Format

```
Security Scanning Configuration Complete
=========================================

Dependency Automation:
  npm audit scripts configured
  Update bot: Renovate (already configured — left unchanged)
  Dependency review workflow added
  Auto-grouping configured

SAST Scanning:
  CodeQL workflow added
  Languages: JavaScript, Python
  Queries: security-extended, security-and-quality
  Scheduled weekly scans

Secret Detection:
  Gitleaks configured with .gitleaks.toml
  Pre-commit hook configured
  TruffleHog workflow added
  Git history scanned: CLEAN

Security Policy:
  SECURITY.md created
  Reporting process documented
  Supported versions defined

CI/CD Integration:
  Security workflow configured
  All scans integrated

Next Steps:
  1. Review and approve dependency-update PRs (Renovate or Dependabot):
     GitHub > Pull Requests > Filter by "dependencies"

  2. Review CodeQL findings:
     GitHub > Security > Code scanning alerts

  3. Enable private vulnerability reporting:
     GitHub > Settings > Security > Private vulnerability reporting

  4. Set up security notifications:
     GitHub > Watch > Custom > Security alerts

  5. Run initial scans:
     git push  # Triggers workflows

Documentation: SECURITY.md
```
