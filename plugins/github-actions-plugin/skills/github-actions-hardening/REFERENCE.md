# GitHub Actions Hardening - Reference

Commit-security verification, the full pre-deployment/monitoring/incident-response checklist, and permission errors for Claude Code GitHub Actions workflows.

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
