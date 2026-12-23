---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: github-actions-auth-security
description: "GitHub Actions auth and security for Claude Code — OIDC, AWS Bedrock, Vertex AI, secrets, permission scoping. Use when setting up workflow authentication or security."
user-invocable: false
allowed-tools: Bash(actionlint *), Bash(yq *), Bash(gitleaks dir *), Bash(gh secret list *), Bash(git log *), Bash(aws sts get-caller-identity *), Bash(aws bedrock list-inference-profiles *), Bash(gcloud auth list *), Bash(gcloud projects get-iam-policy *), Read, Write, Edit, Grep, Glob, WebFetch
---

# GitHub Actions Authentication and Security

## When to Use This Skill

| Use this skill when... | Use claude-code-github-workflows instead when... |
|---|---|
| Choosing between Anthropic API, AWS Bedrock, or Vertex AI authentication | Authoring the workflow trigger, prompt, or job orchestration |
| Scoping `permissions:` blocks to least-privilege per task | Adding a new automation pattern (PR review, issue triage, CI auto-fix) |
| Hardening against prompt injection or external-contributor attack surface | Configuring `--mcp-config` and tool allowlists — see github-actions-mcp-config |
| Setting up or rotating the secrets behind them | Inspecting failing workflow runs — see github-actions-inspection |

Expert knowledge for securing GitHub Actions workflows with Claude Code, including authentication methods, secrets management, and security best practices.

## Authentication Methods

### Anthropic Direct API
```yaml
- uses: anthropics/claude-code-action@v1.0.298
  with:
    anthropic_api_key: ${{ secrets.ANTHROPIC_API_KEY }}
```

**Setup**:
1. Generate API key from Anthropic Console
2. Add to repository: Settings → Secrets → New repository secret
3. Name: `ANTHROPIC_API_KEY`
4. Value: `sk-ant-api03-...`

A Claude subscription token goes into `claude_code_oauth_token`, not
`anthropic_api_key`. To hold no static key at all, use the action's workload
identity inputs (`anthropic_federation_rule_id`, `anthropic_organization_id`)
with `id-token: write`, and leave `anthropic_api_key` unset.

For every method, the job also needs `id-token: write` unless it passes its own
`github_token`: the action exchanges an OIDC token for its GitHub App token.

### AWS Bedrock
```yaml
permissions:
  contents: write
  pull-requests: write
  id-token: write          # OIDC to AWS

steps:
  - uses: actions/checkout@v5.1.0
  - uses: aws-actions/configure-aws-credentials@v4.3.1
    with:
      role-to-assume: ${{ secrets.AWS_ROLE_TO_ASSUME }}
      aws-region: us-west-2          # exported as AWS_REGION for later steps

  - uses: anthropics/claude-code-action@v1.0.298
    with:
      use_bedrock: "true"
      claude_args: --model us.anthropic.claude-sonnet-4-6
```

The provider is chosen by the `use_bedrock` input; there is no region flag in
`claude_args`. The model is an inference-profile id with its region prefix.

**Setup**:
1. Add GitHub's OIDC provider (`token.actions.githubusercontent.com`) to AWS IAM
2. Create an IAM role that trusts it, limited to your repository in the `sub` condition
3. Attach the policy under **Required IAM Permissions** and add the role ARN as `AWS_ROLE_TO_ASSUME`
4. Submit the Anthropic use-case form once per account if Bedrock asks for it

**Required IAM Permissions**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowModelAndInferenceProfileAccess",
      "Effect": "Allow",
      "Action": [
        "bedrock:InvokeModel",
        "bedrock:InvokeModelWithResponseStream",
        "bedrock:ListInferenceProfiles",
        "bedrock:GetInferenceProfile"
      ],
      "Resource": [
        "arn:aws:bedrock:*:*:inference-profile/*",
        "arn:aws:bedrock:*:*:application-inference-profile/*",
        "arn:aws:bedrock:*:*:foundation-model/*"
      ]
    },
    {
      "Sid": "AllowMarketplaceSubscription",
      "Effect": "Allow",
      "Action": ["aws-marketplace:ViewSubscriptions", "aws-marketplace:Subscribe"],
      "Resource": "*",
      "Condition": {
        "StringEquals": {"aws:CalledViaLast": "bedrock.amazonaws.com"}
      }
    }
  ]
}
```

### Google Vertex AI
```yaml
permissions:
  contents: write
  pull-requests: write
  id-token: write          # OIDC to Google Cloud

steps:
  - uses: actions/checkout@v5.1.0    # before auth, which writes its credential file here
  - id: auth
    uses: google-github-actions/auth@v2.1.13
    with:
      workload_identity_provider: ${{ secrets.GCP_WORKLOAD_IDENTITY_PROVIDER }}
      service_account: ${{ secrets.GCP_SERVICE_ACCOUNT }}

  - uses: anthropics/claude-code-action@v1.0.298
    with:
      use_vertex: "true"
      claude_args: --model claude-sonnet-5
    env:
      ANTHROPIC_VERTEX_PROJECT_ID: ${{ steps.auth.outputs.project_id }}
      CLOUD_ML_REGION: us-east5
```

Project and region are environment variables; there are no `--vertex-*` flags.

**Setup**:
1. Create a Workload Identity Pool and a GitHub provider limited to your repository
2. Create a service account with `roles/aiplatform.user` (the action itself needs
   only `aiplatform.endpoints.predict`) and let the pool impersonate it
3. Enable the Claude models in Model Garden
4. Add `GCP_WORKLOAD_IDENTITY_PROVIDER` and `GCP_SERVICE_ACCOUNT` as secrets

A downloaded JSON key (`credentials_json`) also works with the auth step, but it
is a long-lived secret that this setup avoids.

### Microsoft Foundry

Same shape: sign in with `azure/login`, then set `use_foundry: "true"` and the
`ANTHROPIC_FOUNDRY_RESOURCE` environment variable.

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

**Secret Rotation**:
```bash
# 1. Generate a new key in the Anthropic Console
# 2. Update the repository secret (prompts for the value)
gh secret set ANTHROPIC_API_KEY

# 3. Test workflow with new key
# 4. Revoke old key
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

### Authentication Setup Commands

```bash
# Anthropic API
gh secret set ANTHROPIC_API_KEY

# AWS Bedrock
gh secret set AWS_ROLE_TO_ASSUME

# Google Vertex AI
gh secret set GCP_WORKLOAD_IDENTITY_PROVIDER
gh secret set GCP_SERVICE_ACCOUNT
```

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

### Required Secrets

| Authentication | Secrets | Other settings |
|----------------|---------|----------------|
| Anthropic API | `ANTHROPIC_API_KEY` | - |
| AWS Bedrock | `AWS_ROLE_TO_ASSUME` | `aws-region` on the credentials step |
| Vertex AI | `GCP_WORKLOAD_IDENTITY_PROVIDER`, `GCP_SERVICE_ACCOUNT` | `CLOUD_ML_REGION`, `ANTHROPIC_VERTEX_PROJECT_ID` env |

For commit-signature verification, the full security checklist (including CODEOWNERS guidance), and per-provider troubleshooting, see [REFERENCE.md](REFERENCE.md).

For workflow design patterns, see the claude-code-github-workflows skill. For MCP server configuration, see the github-actions-mcp-config skill.
