# GitHub Actions Plugin

**Complete toolkit for GitHub Actions CI/CD workflows, automation, authentication, and inspection.**

This plugin provides comprehensive support for designing, implementing, and managing GitHub Actions workflows and CI/CD pipelines.

## What's Inside

### Skills

All skills are located in the `skills/` directory:

#### Workflow Skills

- **workflow-dev** - Automated development loop with issue creation and TDD
  - Continuous development cycles with issue tracking
  - Test-driven development workflows
  - GitHub issue integration
  - Automated PR creation and CI monitoring

#### Core GitHub Actions Skills

- **claude-code-github-workflows** - Workflow design and automation patterns
  - PR review automation
  - Issue triage workflows
  - CI failure auto-fix
  - Custom trigger configurations
  - Path-filtered reviews
  - External contributor handling
  - Action gotchas: branch-dispatch validation skip that reports success, denials reported only as a count, bot-actor refusal after a `github.token` push

- **github-actions-claude-auth** - Signing Claude in to a provider
  - Anthropic Direct API configuration
  - AWS Bedrock with OIDC
  - Google Vertex AI setup
  - Key rotation and per-provider troubleshooting

- **github-actions-hardening** - Securing a workflow
  - Permission scoping and secrets exposure
  - Script injection and fork pull requests
  - Commit signing
  - Prompt injection prevention

- **github-actions-mcp-config** - MCP server configuration
  - Single and multi-server setups
  - Tool permission patterns
  - Environment variable management
  - Language-specific tool configurations
  - Security best practices

- **github-actions-inspection** - Workflow debugging and inspection
  - Workflow run status checking
  - Log analysis and error extraction
  - Flaky test identification
  - Performance timing analysis
  - Common failure pattern diagnosis

- **gh-workflow-monitoring** - Watching a run until it finishes
  - Blocking `gh run watch` instead of a polling loop or timeout
  - `--exit-status` to chain on a run's outcome
  - Finding the latest in-progress run for a workflow, and waiting for a pushed
    head's checks to register before watching them

#### Auto-Fix Skills

- **github-workflow-auto-fix** - Automated CI failure detection and fixing
  - Triggers on workflow failures via `workflow_run` events
  - Analyzes failure logs and determines root cause
  - Auto-fixes common issues (linting, config, formatting)
  - Opens GitHub issues for complex or external failures
  - Safety guards against infinite loops and bot triggers
  - `--reusable` / `--caller` generate a `workflow_call` template (customizable
    auto-fix criteria, fan-out across PRs, cross-repository usage) — see the
    skill's `REFERENCE.md`

#### CI Diagnosis Skills

- **multirepo-ci-cd** - Diagnosing and rolling out CI across many repos
  - Fetch-first before diagnosing a failure (a stale checkout hides the workflow CI is running)
  - Read through the API, not local clones — a portfolio-wide grep answers a question about what each clone last fetched
  - IaC feature flags as the source of truth for a repo class
  - Why re-running failed jobs replays the stale `@main` reusable workflow, and how to force a fresh event instead

- **ai-review-max-turns** - Triaging a red Claude-powered review check
  - Five causes with opposite responses: budget exhaustion, turn-ceiling overrun, an unpublishable real finding, a completed run flagged `is_error: true`, and a bot-actor refusal before Claude starts
  - `subtype` and `is_error` together, then the finding count, as the discriminator once Claude ran — never the red X
  - Where a turn-ceiling overrun's turns went: the execution-file tool-call listing, and the base-branch config restore that hides a PR's `.claude/` edits in `.claude-pr/`
  - The rotating-failure-set tell for budget exhaustion
  - Why a check skipped by its `file-patterns` filter reports `pass` and is not a control
  - A workflow with ≤1 historical run has no baseline, so rerunning the identical commit becomes the primary discriminator
  - The green runaway (REFERENCE.md): a `synchronize`-triggered review loop has no round counter; draft does not stop it; kill switches and their blast radius

- **actions-billing-usage** - Measuring Actions cost before optimizing it
  - The billing-usage endpoint (the old `/billing/actions` returns 410), filtered by bare repo name
  - Net vs gross, per-SKU grouping, explicit per-month calls for the trend, outcome distribution alongside minutes
  - Per-job rounding: fold trivial work into an existing job; skip with a job-level `if:`
  - Budgets: a stop-usage budget fails every job with zero steps and no log; the cause is only in the check-run annotation. Org budgets API, repo budgets alert-only, no Terraform resource

- **release-artifact-verification** - Confirming a release actually shipped
  - The publish job fails while the tag and GitHub release look perfect — check the artifact at its public address
  - Verify from a directory with no relationship to the source tree
  - Smoke-run an image before pushing it; `docker run` needs `-i` for a heredoc-fed check

### Agent

This plugin ships no agent. For complex pipeline design, use `agents-plugin:ci`.

## Use Cases

### Workflow Development

- Design and implement GitHub Actions workflows
- Configure authentication and secrets management
- Set up MCP servers with proper tool permissions
- Create custom composite actions
- Implement matrix builds for multi-platform testing

### CI/CD Automation

- Automated PR reviews with inline comments
- Issue triage and labeling
- CI failure auto-fix workflows
- Deployment orchestration
- Security scanning integration

### Debugging and Monitoring

- Inspect workflow run status and logs
- Block until an in-progress run finishes with `gh run watch`
- Analyze test failures and identify flaky tests
- Extract error messages and stack traces
- Monitor workflow performance
- Compare working vs failing runs

## Getting Started

### Prerequisites

- GitHub CLI (`gh`) installed and authenticated
- Access to GitHub repositories
- For workflows: ANTHROPIC_API_KEY secret configured

### Basic Workflow Setup

1. Create `.github/workflows/claude.yml`:

```yaml
name: Claude Code

on:
  issue_comment:
    types: [created]
  pull_request_review_comment:
    types: [created]

jobs:
  claude:
    if: contains(github.event.comment.body, '@claude')
    runs-on: ubuntu-latest
    permissions:
      contents: write
      pull-requests: write
      issues: write
      id-token: write
    steps:
      - uses: actions/checkout@v5
      - uses: anthropics/claude-code-action@v1
        with:
          anthropic_api_key: ${{ secrets.ANTHROPIC_API_KEY }}
```

2. Add repository secret: `ANTHROPIC_API_KEY`

3. Install the [Claude GitHub App](https://github.com/apps/claude) on the repository

4. Test by creating an issue and commenting `@claude`

### Inspecting Workflows

```bash
# List recent workflow runs
gh run list --workflow=ci.yml --limit 10

# View failed logs
gh run view <run-id> --log-failed

# Extract errors
gh run view <run-id> --log-failed | grep -i "error\|failed"
```

### Development Automation

Use workflow commands for automated development:

```bash
# Standard development loop
/workflow:dev

# Limit to 3 cycles
/workflow:dev --max-cycles 3

# Focus on bugs only
/workflow:dev --focus bug

```

## Examples

Complete templates, each with the permissions and tools it needs, are in the
`claude-code-github-workflows` skill,
[references/automation-patterns.md](skills/claude-code-github-workflows/references/automation-patterns.md):
PR review, CI failure auto-fix, issue triage, path-filtered review, custom
trigger phrase, and external contributors.

## Configuration

- **Tools and MCP servers**: `claude_args` with `--allowedTools`,
  `--disallowedTools` and `--mcp-config` — see the `github-actions-mcp-config` skill
- **Authentication**: see the `github-actions-claude-auth` skill.
- **Hardening**: see the `github-actions-hardening` skill.
  Claude's commits are unsigned unless `use_commit_signing` or `ssh_signing_key`
  is set

## Troubleshooting

### Workflow Not Triggering

- Check trigger conditions in `if:` clause
- Check GitHub App installation

### Authentication Failures

```bash
# Verify secret exists
gh secret list

# Test API key
curl https://api.anthropic.com/v1/models \
  -H "x-api-key: $ANTHROPIC_API_KEY" \
  -H "anthropic-version: 2023-06-01"
```

### CI Failures

```bash
# Find failing runs
gh run list --status=failure --limit 5

# View detailed logs
gh run view <run-id> --log-failed

# Extract specific errors
gh run view <run-id> --log-failed | grep -E "FAIL|Error" -A 5
```

### Tool Access Issues

- Enable specific tools with `--allowedTools`
- Quote each rule: `'Bash(npm test *)'`; unquoted, it splits at the space
- For `gh run` in the session, set the job's `actions: read` and `additional_permissions`

## Moved skills

`github-social-preview` moved to **git-plugin** (`git-plugin:github-social-preview`). Install git-plugin to keep using it. The name is unchanged (#3899). `github-issue-search` moved with it and has since been removed; use `gh search issues`.

## Integration

This plugin works well with:

- **git-plugin** - For Git operations and repository management; it also holds
  `github-social-preview` (repository preview images), which moved there from this plugin
- **testing-plugin** - For test execution and analysis
- **code-quality-plugin** - For linting and code quality checks
- **python-plugin** / **typescript-plugin** - For language-specific workflows

## Resources

### Official Documentation

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [Claude Code Action](https://github.com/anthropics/claude-code-action)
- [GitHub CLI Manual](https://cli.github.com/manual/)

### Skills Reference

Each skill has detailed documentation including:
- Use cases and when to apply
- Configuration examples
- Best practices
- Troubleshooting guides
- Real-world scenarios

Refer to individual skill files in `skills/` for comprehensive guides.

## Contributing

When adding or modifying workflows:

1. Follow GitHub Actions best practices
2. Use proper security measures (secrets, permissions)
3. Test locally when possible (with `act`)
4. Validate workflow syntax with `actionlint`
5. Document any new patterns or configurations

## License

MIT License - See repository root for details.

## Support

For issues or questions:

1. Check skill documentation in `skills/` directory
2. Review workflow examples in this README
3. Search GitHub issues for similar problems
4. Use the `agents-plugin:ci` agent for complex pipeline design

---

**Part of the Claude Plugins collection** - Modular, composable skills and agents for Claude Code.
