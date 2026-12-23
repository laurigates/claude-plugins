# configure-reusable-workflows Reference

Rules every caller in this file follows:

- `file-patterns` is a **space-separated list of git glob pathspecs**. Braces
  (`**/*.{ts,tsx}`) are not expanded: such a pattern matches no file and the check
  goes green having scanned nothing. Start each pattern with `**/`; a bare `*.py`
  matches the repository root only.
- `max-turns` is left at its default (50). It is a ceiling, not a depth setting: a
  scan that reaches it fails the job.
- The caller's trigger is `pull_request`. The Claude action refuses `push`, and a
  `workflow_dispatch` run looks only at the last commit.

## Security Caller Workflows

### `.github/workflows/claude-security-secrets.yml`

```yaml
name: "Claude: Security secrets"

on:
  pull_request:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: write
  id-token: write

jobs:
  scan:
    uses: laurigates/.github/.github/workflows/reusable-security-secrets.yml@main
    with:
      file-patterns: '**/*'
    secrets: inherit
```

### `.github/workflows/claude-security-owasp.yml`

```yaml
name: "Claude: Security OWASP"

on:
  pull_request:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: write
  id-token: write

jobs:
  scan:
    uses: laurigates/.github/.github/workflows/reusable-security-owasp.yml@main
    with:
      file-patterns: '**/*.js **/*.ts **/*.jsx **/*.tsx **/*.py'
      fail-on-critical: true
    secrets: inherit
```

### `.github/workflows/claude-security-deps.yml`

Runs osv-scanner, not Claude: it needs no secret, reads every lockfile it
recognises, and on a pull request runs only when one changed.

```yaml
name: "Security: Dependency audit"

on:
  pull_request:
    branches: [main]
  schedule:
    - cron: '0 6 * * 1'
  workflow_dispatch:

permissions:
  contents: read

jobs:
  audit:
    uses: laurigates/.github/.github/workflows/reusable-security-deps.yml@main
    with:
      fail-on-high: true  # default false: report only
```

## Quality Caller Workflows

### `.github/workflows/claude-quality-typescript.yml`

```yaml
name: "Claude: Quality TypeScript"

on:
  pull_request:
    branches: [main]
    paths:
      - '**/*.ts'
      - '**/*.tsx'
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: write
  id-token: write

jobs:
  analyze:
    uses: laurigates/.github/.github/workflows/reusable-quality-typescript.yml@main
    with:
      file-patterns: '**/*.ts **/*.tsx'
      strict-mode: true
    secrets: inherit
```

### `.github/workflows/claude-quality-code-smell.yml`

```yaml
name: "Claude: Quality code smell"

on:
  pull_request:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: write
  id-token: write

jobs:
  analyze:
    uses: laurigates/.github/.github/workflows/reusable-quality-code-smell.yml@main
    with:
      file-patterns: '**/*.js **/*.ts **/*.jsx **/*.tsx **/*.py'
      severity-threshold: 'medium'
    secrets: inherit
```

### `.github/workflows/claude-quality-async.yml`

```yaml
name: "Claude: Quality async"

on:
  pull_request:
    branches: [main]
    paths:
      - '**/*.ts'
      - '**/*.tsx'
      - '**/*.js'
      - '**/*.jsx'
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: write
  id-token: write

jobs:
  analyze:
    uses: laurigates/.github/.github/workflows/reusable-quality-async.yml@main
    with:
      file-patterns: '**/*.js **/*.ts **/*.jsx **/*.tsx'
    secrets: inherit
```

## Accessibility Caller Workflows

### `.github/workflows/claude-a11y-wcag.yml`

```yaml
name: "Claude: A11y WCAG"

on:
  pull_request:
    branches: [main]
    paths:
      - '**/*.tsx'
      - '**/*.jsx'
      - '**/*.vue'
      - '**/*.svelte'
      - '**/*.html'
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: write
  id-token: write

jobs:
  check:
    uses: laurigates/.github/.github/workflows/reusable-a11y-wcag.yml@main
    with:
      file-patterns: '**/*.tsx **/*.jsx **/*.vue **/*.svelte **/*.html'
      wcag-level: 'AA'
    secrets: inherit
```

### `.github/workflows/claude-a11y-aria.yml`

```yaml
name: "Claude: A11y ARIA"

on:
  pull_request:
    branches: [main]
    paths:
      - '**/*.tsx'
      - '**/*.jsx'
      - '**/*.vue'
      - '**/*.svelte'
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: write
  id-token: write

jobs:
  check:
    uses: laurigates/.github/.github/workflows/reusable-a11y-aria.yml@main
    with:
      file-patterns: '**/*.tsx **/*.jsx **/*.vue **/*.svelte'
    secrets: inherit
```

## PR Governance Caller Workflows

### `.github/workflows/merge-method.yml`

Recommends rebase or squash per PR (rule table: `plugins/git-plugin/skills/github-pr-title/merge-strategies.md`
in claude-plugins). The check is never required. Writes made with `GITHUB_TOKEN`
do not trigger new workflow runs, so the label the job sets cannot retrigger it.

```yaml
name: "PR: Merge method"

on:
  pull_request:
    types: [opened, synchronize, reopened, edited, labeled, unlabeled]

permissions:
  checks: write
  pull-requests: write
  contents: read

jobs:
  merge-method:
    uses: laurigates/.github/.github/workflows/reusable-merge-method.yml@main
```
