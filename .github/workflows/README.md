# GitHub Actions Workflows

This directory contains GitHub Actions workflows for the claude-plugins repository.

## Naming Convention

All workflows use the `name:` pattern `<Domain>: <Action> [<target>]` so the Actions UI sidebar groups related workflows alphabetically.

- **Domain** — Title Case noun. Matches the workflow's category, not necessarily its filename.
- **Colon + space** as separator (mirrors conventional-commit scope style).
- **Action** — sentence case, short imperative or noun phrase. No trailing punctuation.
- **Target** — kebab-case identifier (script, plugin, target name) when relevant.
- **Quotes required** — colons must be quoted in YAML scalars: `name: "Plugin: Lint skills"`.

When adding a workflow, pick the existing domain that fits or extend the table below with a new one — don't introduce a one-off prefix.

### Domains in use

| Domain | Used for |
|--------|----------|
| `Claude:` | Claude Code-driven workflows (PR reviews, @-mentions, scheduled reviews) |
| `Plugin:` | Plugin infrastructure — PR checks, config validation, skill operations, scheduled audits |
| `Release:` | release-please ecosystem — version bumps, changelog, release-PR doc audit, conflict repair, stuck-label cleanup |
| `PR:` | Cross-cutting PR governance — conflict resolution, conventional-commit enforcement, secret scanning |
| `Auto-fix:` | Autonomous CI failure remediation triggered by `workflow_run` |
| `Test:` | Repo test suites — skill-local regression tests, the adapters (skill-discovery core) suite |
| `Sync:` | Cross-repo artifact sync — regenerate compiled prompts for the extracted agent CLIs and PR them to their standalone repos |
| _(none)_ | Callers of `laurigates/.github` reusable workflows, named alike in every repo |

### Sorted name list

```
Auto-fix: CI failures
Claude: @mentions
Claude: Changelog review
Claude: Research radar
Issue labels
Merge Method
OpenCode review
PR: Auto-resolve conflicts
PR: Enforce conventional commits
PR: Secret scan
Plugin: Config drift audit
Plugin: Enablement drift
Plugin: Feature-flag upstream review
Plugin: Fleet drift audit
Plugin: Golden-set evaluation
Plugin: Lint skills
Plugin: Model comparison
Plugin: Obsidian CLI changelog review
Plugin: PR checks
Plugin: Scheduled audits
Plugin: Skill splitter
Plugin: Stranded-work audit
Plugin: Validate configs
Plugin: Workflow model audit
Release: Clear autorelease labels
Release: Fix release-please conflicts
Release: PR documentation audit
Release: release-please
Sync: agent prompts
Test: Adapters
Test: Skill scripts
```

## Cross-workflow references

When a workflow references another by display name (e.g. `on.workflow_run.workflows`), update the reference whenever the target's `name:` changes. The current cross-references live in `github-workflow-auto-fix.yml`.

## Known limitations

### OIDC token validation failure on workflow-modifying PRs

A PR that modifies a `pull_request`-triggered workflow running `anthropics/claude-code-action` (none today: `release-pr-doc-audit.yml` was the last until its Claude step was removed in #3205) will see a `401 Unauthorized – Workflow validation failed` error in that workflow's Claude step. This is a GitHub Actions platform limitation: OIDC token exchange validates that the workflow file content is identical to the version on the default branch. PRs modifying workflows fail this check because the executing workflow file differs from `main`.

This failure is not a code issue and requires no action — it resolves automatically when the PR merges to the default branch. The workflow then re-runs successfully on the merged commit.

See [#1204](https://github.com/laurigates/claude-plugins/issues/1204) for details.
