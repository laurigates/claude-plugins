# CI Workflow Templates

Used by **Required Workflows**: the full YAML for each standard workflow file, with its key features and prerequisites. Read the section for the workflow you are citing, diffing, or scaffolding.

## 1. Container Build Workflow

**File**: `.github/workflows/container-build.yml`

Multi-platform container build with GHCR publishing:

```yaml
name: "Container: Build"

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
  release:
    types: [published]

env:
  REGISTRY: ghcr.io
  IMAGE_NAME: ${{ github.repository }}

jobs:
  build:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: write

    steps:
      - uses: actions/checkout@v7.0.1

      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v4.4.1

      - name: Log in to Container Registry
        if: github.event_name != 'pull_request'
        uses: docker/login-action@v4.8.0
        with:
          registry: ${{ env.REGISTRY }}
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}

      - name: Extract metadata
        id: meta
        uses: docker/metadata-action@v6.2.0
        with:
          images: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}
          tags: |
            type=ref,event=branch
            type=ref,event=pr
            type=semver,pattern={{version}}
            type=semver,pattern={{major}}.{{minor}}

      - name: Build and push
        uses: docker/build-push-action@v7.4.0
        with:
          context: .
          platforms: linux/amd64,linux/arm64
          push: ${{ github.event_name != 'pull_request' }}
          tags: ${{ steps.meta.outputs.tags }}
          labels: ${{ steps.meta.outputs.labels }}
          cache-from: type=gha
          cache-to: type=gha,mode=max
          secrets: |
            sentry_auth_token=${{ secrets.SENTRY_AUTH_TOKEN }}
```

**Key features:**
- Multi-platform builds (amd64, arm64)
- GitHub Container Registry (GHCR)
- Semantic version tagging
- Build caching with GitHub Actions cache
- Sentry token passed as a build secret, for source map upload. The Dockerfile reads it with `RUN --mount=type=secret,id=sentry_auth_token,env=SENTRY_AUTH_TOKEN`; a `build-args` entry would be stored in the image history

## 3. ArgoCD Auto-merge Workflow (Optional)

**File**: `.github/workflows/argocd-automerge.yml`

Creates, approves and auto-merges a PR for each `image-updater-**` branch that
ArgoCD Image Updater pushes. The template, the token rules and the repository
settings it needs are in
[configure-argocd-automerge](../../configure-argocd-automerge/SKILL.md).

## 4. Test Workflow (Recommended)

**File**: `.github/workflows/test.yml`

The pipeline runs the test pyramid in stages, fastest first (Fowler/Vocke,
*The Practical Test Pyramid*):

| Stage | Runs | When | Fails fast because |
|---|---|---|---|
| `unit` | lint, type check, unit tests with coverage | every push and PR | seconds; most faults surface here |
| `integration` | integration and contract tests, one boundary each | after `unit` passes | needs services; pointless if a unit test is red |
| `e2e` | the critical user journeys only | push to `main`, merge queue, before deploy | slowest and flakiest; a PR changing a journey can opt in |

Each stage runs only what the stage before it cannot see. A behaviour already
asserted in `unit` is not asserted again in `e2e`; a failure that only `e2e`
catches means a lower test is missing.

```yaml
name: "Test: Suite"

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
    # labeled: adding the e2e label to an open PR starts a run
    types: [opened, synchronize, reopened, labeled]
  merge_group:

concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.ref }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

permissions:
  contents: read

jobs:
  unit:
    runs-on: ubuntu-latest
    timeout-minutes: 10
    steps:
      - uses: actions/checkout@v7.0.1
      - uses: actions/setup-node@v7.2.0
        with:
          node-version: '26'
          cache: 'npm'
      - run: npm ci
      - run: npm run lint
      - run: npm run typecheck
      - run: npm run test:unit -- --coverage
      - uses: codecov/codecov-action@v6.0.2
        with:
          files: ./coverage/lcov.info
          flags: unit

  integration:
    needs: unit
    runs-on: ubuntu-latest
    timeout-minutes: 20
    services:
      postgres:
        image: postgres:17-alpine
        env:
          POSTGRES_PASSWORD: test
        ports: ['5432:5432']
        options: >-
          --health-cmd pg_isready --health-interval 5s --health-retries 10
    steps:
      - uses: actions/checkout@v7.0.1
      - uses: actions/setup-node@v7.2.0
        with:
          node-version: '26'
          cache: 'npm'
      - run: npm ci
      - run: npm run test:integration
        env:
          DATABASE_URL: postgresql://postgres:test@localhost:5432/postgres
      - run: npm run test:contract

  e2e:
    needs: integration
    # Critical journeys only. On a PR, add the `e2e` label to opt in when a
    # journey's wiring (auth, routing, checkout) changed.
    if: >-
      github.event_name != 'pull_request' ||
      contains(github.event.pull_request.labels.*.name, 'e2e')
    runs-on: ubuntu-latest
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@v7.0.1
      - uses: actions/setup-node@v7.2.0
        with:
          node-version: '26'
          cache: 'npm'
      - run: npm ci
      - run: npx playwright install --with-deps chromium
      - run: npm run test:e2e
```

Adapt it as follows:

- **Scripts.** The stages map to `test:unit`, `test:integration`,
  `test:contract` and `test:e2e`, so each tier can also run locally on its
  own. In Python, use `pytest -m "not integration and not e2e"`,
  `-m integration` and `-m e2e`.
- **Services.** Drop the `services:` block when integration tests use
  Testcontainers or stub servers.
- **Deploy gate.** A deploy job `needs: e2e`. With a Pact broker, it also runs
  `can-i-deploy` (`configure-plugin:configure-api-tests`).
- **Labels.** The opt-in label must exist in the repository. The `labeled`
  type makes adding it start a run; it also reruns the suite for any other
  label, so drop it where labels change often and push to start e2e instead.

## 5. Claude Auto-Fix Workflow (Optional)

**File**: `.github/workflows/claude-auto-fix.yml`

Automated CI failure analysis and remediation using Claude Code Action:

```yaml
name: "Auto-fix: CI failures"

on:
  workflow_run:
    # Customize: list the CI workflow display names to monitor.
    # The strings here must match the target workflows' `name:` values exactly.
    workflows: ["Test: Suite"]
    types: [completed]
  workflow_dispatch:
    inputs:
      run_id:
        description: "Failed workflow run ID to analyze"
        required: true
        type: string

concurrency:
  group: auto-fix-${{ github.event.workflow_run.head_branch || github.ref_name }}
  cancel-in-progress: false
```

**Key features:**
- Triggers on `workflow_run` completion for monitored workflows
- Gathers failure logs and context automatically
- Deduplication: caps open auto-fix PRs at 3
- Loop prevention: skips commits starting with `fix(auto):`
- Auto-fixable failures get a fix PR; complex failures get a GitHub issue
- Uses `anthropics/claude-code-action@v1` with scoped tool permissions

**Prerequisites:**
- `CLAUDE_CODE_OAUTH_TOKEN` secret configured in repository settings
- At least one CI workflow to monitor (customize `workflows:` list)

For the full template, see the [Claude Auto-Fix Workflow Template](../../configure-workflows/REFERENCE.md#claude-auto-fix-workflow-template) in configure-workflows.
