---
created: 2025-12-16
modified: 2027-01-02
reviewed: 2026-12-23
name: github-actions-hardening
description: "Harden a GitHub Actions workflow, above all one that runs Claude: permissions scoping, secrets, script and prompt injection, fork PRs, commit signing. Use when writing or auditing workflow security."
user-invocable: false
allowed-tools: Bash(actionlint *), Bash(yq *), Bash(gitleaks dir *), Bash(git log *), Read, Write, Edit, Grep, Glob, WebFetch
---

# GitHub Actions Hardening

## When to Use This Skill

| Use this skill when... | Use another skill instead when... |
|---|---|
| Scoping `permissions:` blocks to least-privilege per task | Signing Claude in to the Anthropic API, Bedrock, Vertex AI or Foundry — see github-actions-claude-auth |
| Hardening against script injection, prompt injection or fork pull requests | Authoring the trigger, prompt or jobs, or adding an automation pattern — see claude-code-github-workflows |
| Auditing what secrets and signing a workflow uses | Configuring `--mcp-config` and tool allowlists — see github-actions-mcp-config |

## Security Best Practices

### Critical Security Rules

**Security Requirements:**
- Use `${{ secrets.SECRET_NAME }}` for all credentials (keep credentials out of code)
- Implement minimal required permissions (scope to actual needs)
- Validate and sanitize all external inputs
- Enable commit signing where it is required: Claude's commits are unsigned unless `use_commit_signing: true` or `ssh_signing_key` is set
- Isolate secrets to their intended repositories

**Additional Best Practices:**
- Review generated code before merging
- Use OIDC for cloud provider authentication when possible
- Rotate secrets periodically

### Secrets Management

**Secure Configuration**:
```yaml
# WRONG - Never hardcode!
- uses: anthropics/claude-code-action@v1.0.298
  with:
    anthropic_api_key: "sk-ant-api03-..."  # gitleaks:allow

# CORRECT - Always use secrets
- uses: anthropics/claude-code-action@v1.0.298
  with:
    anthropic_api_key: ${{ secrets.ANTHROPIC_API_KEY }}
```

**Secret Scope**:
- Use repository secrets for single-repo access
- Use environment secrets for deployment-specific keys
- Use organization secrets for shared resources
- Mask secrets in logs: `echo "::add-mask::$SECRET"`

### Permission Scoping

**Always include an explicit `permissions:` block.** Without one, the
`GITHUB_TOKEN` inherits the repository's default scope. With one, anything
unlisted is `none`. Set a read-only default at the top level and escalate only
in the jobs that need write:

```yaml
permissions:
  contents: read           # Top-level read-only default

jobs:
  fix:
    permissions:
      contents: write       # Escalate only where the job needs it
      pull-requests: write
```

Also set the repository default `GITHUB_TOKEN` permission to read-only
(Settings → Actions → General → Workflow permissions) so a workflow that forgets
its block still starts from least privilege.

**Permission Requirements by Task**:

| Task | Required Permissions |
|------|---------------------|
| Code changes | `contents: write` |
| PR comments | `pull-requests: write` |
| Issue comments | `issues: write` |
| Claude App token exchange, cloud OIDC | `id-token: write` |
| Reading CI runs and logs | `actions: read`, plus `additional_permissions: \|` with `actions: read` when the session itself reads runs with gh |
| Read-only review | `contents: read` |

### Script Injection (Untrusted Workflow Input)

Distinct from *prompt* injection below. Any run-context value an external user
controls — issue/PR titles and bodies, comment bodies, branch and base ref
names, author and label names — is attacker-controlled. Interpolating it
directly into a `run:` script via `${{ … }}` hands shell execution to anyone who
can open a PR or comment.

```yaml
# WRONG — `a"; rm -rf / #` in the PR title runs as shell
- run: echo "Reviewing: ${{ github.event.pull_request.title }}"

# CORRECT — bind to an env var, reference the quoted shell variable (data, not code)
- env:
    PR_TITLE: ${{ github.event.pull_request.title }}
  run: echo "Reviewing: $PR_TITLE"
```

For anything beyond a trivial echo, prefer a JavaScript action that receives the
context value as an argument over building a shell string.

### Prompt Injection Prevention

Asking the model to sanitize its own input, or filtering a comment for
`<script>` in `if:`, stops nothing. What limits an injected instruction is what
the session is able to do:

- **Narrow the tools.** `--permission-mode acceptEdits` with a short
  `--allowedTools` list. The default auto mode is a safety review, not a
  boundary, and an allow rule skips the review.
- **Narrow the token.** The fewer `permissions:` the job has, the less an
  injected instruction can use. Keep other secrets out of the job.
- **Narrow the text.** On a public repository, `include_comments_by_actor` lists
  whose comments reach Claude, and `exclude_comments_by_actor` drops noisy bots.
- **Tell it which text is data.** Say in the prompt that the issue, PR or diff is
  untrusted. This helps and is not a control.

The action already strips HTML comments and invisible characters from the issue
and PR text it adds to the prompt; text that Claude fetches itself is not
filtered.

### Access Control

**Repository Access**: the action checks that the account behind an issue, PR or
comment event has write access, and refuses bots that are not in `allowed_bots`,
so no `if:` is needed for safety. An `author_association` filter only saves the
runner minutes of a run that would be refused:

```yaml
if: |
  contains(github.event.comment.body, '@claude') &&
  contains(fromJSON('["OWNER","MEMBER","COLLABORATOR"]'), github.event.comment.author_association)
```

`allowed_non_write_users` turns the check off for the users it names (and needs
the `github_token` input). Use it only in jobs with minimal permissions, such as
issue labelling.

**Branch Protection**:
- Require PR reviews before merging Claude changes
- Require status checks to pass
- Require signed commits (then set one of the action's signing inputs)
- Restrict push to protected branches
- Enable security scanning

**External Contributors**:

`pull_request_target` runs in the **base** repository context — it has access to
secrets and a write-capable token even for a PR from a fork. The hazard: if the
same job checks out and then **builds or executes** untrusted PR head code, that
code can exfiltrate the secrets. Keep secrets away from any step that touches PR
content, and never run untrusted build/test steps in a `pull_request_target` job.

The action skips fork PRs unless `allow_fork_prs: "true"`, and on PRs from
authors without write access it denies common commands that run repository code
(`restrict_untrusted_prs`, on by default). Neither covers a step you add
yourself. A complete template that reads the change through the API and never
checks out the head is in the claude-code-github-workflows skill, under
External Contributor Handling.

## Quick Reference

### Security Validation

```bash
# Validate workflow syntax
actionlint .github/workflows/claude.yml

# Check for hardcoded secrets
gitleaks dir .

# Audit permissions (top level, then per job)
yq '.permissions, .jobs.*.permissions' .github/workflows/claude.yml

# Is a commit verified on GitHub? (a local git verify-commit needs the signer's key)
gh api "repos/{owner}/{repo}/commits/<sha>" --jq .commit.verification
```

For commit-signature verification, the full security checklist (including CODEOWNERS guidance) and permission-denied errors, see [REFERENCE.md](REFERENCE.md).
