---
created: 2025-12-16
modified: 2027-01-02
reviewed: 2027-01-02
name: github-actions-claude-auth
description: "Sign claude-code-action in to a provider from GitHub Actions: Anthropic API key or OAuth token, AWS Bedrock, Vertex AI, Foundry via OIDC. Use when setting up, rotating or debugging its credentials."
user-invocable: false
allowed-tools: Bash(gh secret list *), Bash(aws sts get-caller-identity *), Bash(aws bedrock list-inference-profiles *), Bash(gcloud auth list *), Bash(gcloud projects get-iam-policy *), Read, Write, Edit, Grep, Glob, WebFetch
---

# GitHub Actions: Signing Claude In

## When to Use This Skill

| Use this skill when... | Use another skill instead when... |
|---|---|
| Choosing between the Anthropic API, AWS Bedrock, Vertex AI or Foundry | Scoping `permissions:`, secrets exposure or injection risk — see github-actions-hardening |
| Setting up OIDC and the secrets behind a provider | Authoring the trigger, prompt or jobs — see claude-code-github-workflows |
| The action fails to authenticate, or a key needs rotating | Configuring `--mcp-config` and tool allowlists — see github-actions-mcp-config |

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

## Rotating a Key

```bash
# 1. Generate a new key in the Anthropic Console
# 2. Update the repository secret (prompts for the value)
gh secret set ANTHROPIC_API_KEY

# 3. Test workflow with new key
# 4. Revoke old key
```

## Setting the Secrets

```bash
# Anthropic API
gh secret set ANTHROPIC_API_KEY

# AWS Bedrock
gh secret set AWS_ROLE_TO_ASSUME

# Google Vertex AI
gh secret set GCP_WORKLOAD_IDENTITY_PROVIDER
gh secret set GCP_SERVICE_ACCOUNT
```

## Required Secrets

| Authentication | Secrets | Other settings |
|----------------|---------|----------------|
| Anthropic API | `ANTHROPIC_API_KEY` | - |
| AWS Bedrock | `AWS_ROLE_TO_ASSUME` | `aws-region` on the credentials step |
| Vertex AI | `GCP_WORKLOAD_IDENTITY_PROVIDER`, `GCP_SERVICE_ACCOUNT` | `CLOUD_ML_REGION`, `ANTHROPIC_VERTEX_PROJECT_ID` env |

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
