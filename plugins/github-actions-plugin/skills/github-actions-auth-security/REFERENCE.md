# GitHub Actions Authentication and Security - Reference

Commit-security verification, the full pre-deployment/monitoring/incident-response checklist, and per-provider troubleshooting for Claude Code GitHub Actions workflows.

## Commit Security

Commits Claude makes are unsigned by default, whatever `contents:` permission
the job has. Two inputs change that:

| Input | How it signs | Limit |
|-------|--------------|-------|
| `use_commit_signing: true` | Commits through the GitHub API, verified as the GitHub App | No rebase, cherry-pick or other git CLI history work |
| `ssh_signing_key: ${{ secrets.SSH_SIGNING_KEY }}` (with `bot_id`, `bot_name`) | `git` signs with an SSH key registered as a *signing* key on the account | You hold the key |

**Commit Verification**:
```bash
# What GitHub shows as "Verified"
gh api "repos/{owner}/{repo}/commits/<commit-sha>" --jq .commit.verification

# Signature status and author of recent commits (G good, N none, E cannot check: key missing)
git log -5 --format='%h %G? %an <%ae>'
```

## Security Checklist

### Pre-Deployment
- [ ] All credentials use GitHub secrets
- [ ] Explicit `permissions:` block, read-only default + per-job escalation
- [ ] Repo default `GITHUB_TOKEN` permission set to read-only
- [ ] Untrusted run-context values pass through an `env:` var (no `${{ … }}` in `run:`)
- [ ] Third-party actions SHA-pinned (and kept current by Renovate or Dependabot)
- [ ] `/.github/workflows/` listed in `.github/CODEOWNERS` (ownership + auto-requested review; see [§ CODEOWNERS: ownership vs. enforcement](#codeowners-ownership-vs-enforcement) before making it a merge gate)
- [ ] Actions blocked from creating/approving PRs unless a workflow needs it
- [ ] Input validation implemented
- [ ] Branch protection rules enabled
- [ ] Security scanning enabled

#### CODEOWNERS: ownership vs. enforcement

`.github/CODEOWNERS` alone names an owner per path and makes GitHub
auto-request their review — pure upside, enable it anywhere. Turning it into a
merge **gate** is a separate branch-protection setting, "Require review from
Code Owners", and that one needs a look at who the owners are first.

**GitHub does not count a PR author's own approval toward the code-owner
requirement.** So on a repo where the listed owner is also the author of nearly
every PR touching those paths — a solo maintainer, or a path only one
team member ever edits — enabling it means each of those PRs needs a second
reviewer who does not exist, or an admin bypass on every merge. The setting
stops being a review aid and becomes a merge block.

Enable it when the owner list contains someone other than the usual author (a
second maintainer, or a bot account that can approve); leave it off when it does
not, and record that as a decision rather than an oversight. Either way the
CODEOWNERS file keeps earning its place.

### Monitoring
- [ ] Workflow logs reviewed regularly
- [ ] Unusual activity monitored
- [ ] API usage tracked
- [ ] Failed authentication attempts logged
- [ ] Commit signatures verified

### Incident Response
- [ ] Secret rotation procedure documented
- [ ] Access revocation process defined
- [ ] Audit trail maintained
- [ ] Security contact established
- [ ] Recovery plan documented

## Troubleshooting

### Authentication Failures
```bash
# Verify secret exists (names only)
gh secret list

# Test API key locally
# Any current model ID works here; a retired ID returns not_found_error and
# looks like a bad key, which returns authentication_error
curl https://api.anthropic.com/v1/messages \
  -H "x-api-key: $ANTHROPIC_API_KEY" \
  -H "anthropic-version: 2023-06-01" \
  -H "content-type: application/json" \
  -d '{"model":"claude-haiku-5-5","max_tokens":10,"messages":[{"role":"user","content":"test"}]}'
```

### Permission Denied Errors
```yaml
# Ensure proper permissions
permissions:
  contents: write       # For code changes
  pull-requests: write  # For PR operations
  issues: write         # For issue operations
  actions: read         # For CI/CD access

# Check branch protection rules
# Settings → Branches → Branch protection rules

# Verify GitHub App installation
# Settings → GitHub Apps → Claude
```

### AWS Bedrock Issues
```bash
# Verify IAM role
aws sts get-caller-identity

# Which inference-profile ids exist in the region
aws bedrock list-inference-profiles --region us-west-2 \
  --query "inferenceProfileSummaries[?contains(inferenceProfileId, 'anthropic')].inferenceProfileId"
```

"Not authorized to perform sts:AssumeRoleWithWebIdentity" means the role's trust
policy does not match the token: compare its `sub` condition with the
repository, branch or environment the job runs in, and check `id-token: write`.

### Vertex AI Issues
```bash
# Which account is active
gcloud auth list

# Roles granted to the service account
gcloud projects get-iam-policy "$PROJECT_ID" \
  --flatten='bindings[].members' \
  --filter="bindings.members:serviceAccount:$SERVICE_ACCOUNT" \
  --format='value(bindings.role)'
```

A 404 for a model usually means it is not enabled in Model Garden, or not
offered in `CLOUD_ML_REGION`.
