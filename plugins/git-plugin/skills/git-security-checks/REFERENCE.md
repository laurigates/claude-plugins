# Git Security Checks - Reference

Detailed gitleaks patterns, false-positive management, leak remediation, CI/CD integration, troubleshooting, and the complete command reference.

## Common Secret Patterns

Gitleaks ships with over 200 built-in rules covering:

- **API Keys**: AWS, GitHub, Stripe, Google, Azure, etc.
- **Authentication Tokens**: JWT, OAuth tokens, session tokens
- **Passwords**: Hardcoded passwords in config files
- **Private Keys**: RSA, SSH, PGP private keys
- **Database Credentials**: Connection strings with passwords
- **Generic Secrets**: High-entropy strings that look like secrets

### Examples of What Gets Detected

```bash
# Detected: Hardcoded API key
API_KEY = "sk_live_abc123def456ghi789"  # gitleaks:allow

# Detected: AWS credentials
aws_access_key_id = AKIAIOSFODNN7EXAMPLE  # gitleaks:allow

# Detected: Database password
DB_URL = "postgresql://user:Pa$$w0rd@localhost/db"  # gitleaks:allow

# Detected: Private key  # gitleaks:allow
-----BEGIN RSA PRIVATE KEY-----  # gitleaks:allow
MIIEpAIBAAKCAQEA...  # gitleaks:allow
```

## Managing False Positives

### Excluding Files

In `.gitleaks.toml`, under the `[extend]` block that loads the default rules (an
`[[allowlists]]` table on its own loads zero rules):

```toml
[extend]
useDefault = true

[[allowlists]]
paths = [
    '''package-lock\.json$''',
    '''.*\.lock$''',
]
```

### Inline Ignore Comments

```python
# In code, mark false positives
api_key = "test-key-1234"  # gitleaks:allow

# Works in any language comment style
password = "fake-password"  # gitleaks:allow
```

## Security Best Practices

### Never Commit Secrets

- **Use environment variables**: Store secrets in .env files (gitignored)
- **Use secret managers**: AWS Secrets Manager, HashiCorp Vault, etc.
- **Use CI/CD secrets**: GitHub Secrets, GitLab CI/CD variables
- **Rotate leaked secrets**: If accidentally committed, rotate immediately

### Secrets File Management

```bash
# Example .gitignore for secrets
.env
.env.local
.env.*.local
*.pem
*.key
credentials.json
config/secrets.yml
.api_tokens
```

### Handling Legitimate Secrets in Repo

For test fixtures or examples:

```bash
# 1. Use obviously fake values
API_KEY = "fake-key-for-testing-only"  # gitleaks:allow

# 2. Use placeholders
API_KEY = "<your-api-key-here>"  # gitleaks:allow

# 3. Add path exclusion in .gitleaks.toml for test fixtures
```

## Emergency: Secret Leaked to Git History

If a secret is committed and pushed:

### Immediate Actions

```bash
# 1. ROTATE THE SECRET IMMEDIATELY
# - Change passwords, revoke API keys, regenerate tokens
# - Do this BEFORE cleaning git history

# 2. If the commit is NOT pushed yet: take the secret out of it
# (edit the file first)
git add path/to/file
git commit --amend --no-edit
```

A pushed secret is public from that moment, and rotation is the fix. Rewriting history
is optional cleanup: GitHub keeps the old commits reachable by SHA, in forks and in
pull requests, until its support removes them.

### Full History Cleanup

```bash
# Rewrites every commit hash: agree with everyone who has a clone first.
# Run it in a fresh clone; it removes the origin remote on purpose.
# It is a separate tool: uv tool install git-filter-repo
git filter-repo --path path/to/secret/file --invert-paths

# Or replace the string in all files. Keep the file with the secret outside the repo.
git filter-repo --replace-text ../replacements.txt   # line: <secret>==>REDACTED
```

### Prevention

```bash
# Scans the staged files, so stage first
pre-commit run gitleaks

# Check what's being committed
git diff --cached

# Use .gitignore for sensitive files
echo ".env" >> .gitignore
echo ".api_tokens" >> .gitignore
```

## Workflow Integration

### Daily Development Flow

```bash
git add src/feature.ts
git diff --cached  # Review changes
gitleaks git --staged --redact --verbose .
git commit -m "feat(feature): add new capability"  # the hook scans again
```

### CI/CD Integration

```yaml
# Example GitHub Actions workflow
name: Security Checks

on: [push, pull_request]

jobs:
  security:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7.0.1
        with:
          fetch-depth: 0
      - name: Gitleaks
        uses: gitleaks/gitleaks-action@v3.0.0
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          GITLEAKS_LICENSE: ${{ secrets.GITLEAKS_LICENSE }} # organizations only
```

Add `permissions: contents: read`, and pin both actions to a commit SHA. In an
organization the action needs a licence key; the gitleaks binary does not.

## Troubleshooting

### Too Many False Positives

```bash
# Check what rules are triggering
gitleaks git --report-format json --report-path - --redact . | jq -r '.[].RuleID' | sort | uniq -c

# Add targeted allowlists in .gitleaks.toml
# Use path exclusions for test fixtures
# Use regex exclusions for known safe patterns
# Use inline gitleaks:allow for individual lines
```

### Pre-commit Hook Failing

```bash
# Run pre-commit in verbose mode
pre-commit run gitleaks --verbose

# Check gitleaks config validity
gitleaks git --verbose --log-level debug .

# Update pre-commit hooks
pre-commit autoupdate
```

### Scanning Git History

```bash
# Scan entire git history for leaked secrets
gitleaks git --log-opts="--all" .

# Scan specific commit range
gitleaks git --log-opts="HEAD~10..HEAD" .

# Report only what is new since a first scan (the report holds the secrets: do not commit it)
gitleaks git --report-path baseline.json .
gitleaks git --baseline-path baseline.json .
```

## Tools Reference

### Gitleaks Commands

```bash
gitleaks git .                                    # history of the current branch
gitleaks git --log-opts="--all" .                 # every branch
gitleaks git --log-opts="main..HEAD" .            # one range
gitleaks git --staged .                           # the index
gitleaks dir .                                    # files on disk
gitleaks git --config path/to/config.toml .
gitleaks git --redact --verbose .
gitleaks git --report-format json --report-path report.json .   # also csv, junit, sarif
```

### pre-commit Commands

```bash
# Install hooks
pre-commit install

# Run all hooks
pre-commit run --all-files

# Run specific hook
pre-commit run gitleaks

# Update hook versions
pre-commit autoupdate

# Uninstall hooks
pre-commit uninstall
```
