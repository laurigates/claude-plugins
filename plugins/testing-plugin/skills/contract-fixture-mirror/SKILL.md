---
created: 2026-12-13
modified: 2026-12-23
reviewed: 2026-12-23
name: contract-fixture-mirror
description: "Cross-repo contract fixtures kept byte-identical by a CI drift check, a broker-free consumer-driven contract. Use when two repos mirror a payload fixture or 'change both together' needs enforcing."
args: "[--project-dir <dir>] [--manifest <file>]"
argument-hint: "[--project-dir <dir>] [--manifest <file>]"
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/scripts/contract-mirrors.sh *), Read, Glob, Grep
---

# /test:contract-fixture-mirror

Two services that exchange a payload each keep a copy of it as a test fixture.
The producer asserts it renders the fixture; the consumer asserts it parses it.
That is a consumer-driven contract (Fowler/Vocke, *The Practical Test
Pyramid*) without a broker, and it holds only while both copies are equal.
This skill adds the check that keeps them equal.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Two or three repos you own share a payload and a CLAUDE.md says "change both together" | Many consumers, independent teams, or versioned deploys: Pact with a broker, `configure-plugin:configure-api-tests` |
| A drift between the copies has already shipped once | A single repo validates a response against its own schema: `configure-plugin:configure-api-tests` (OpenAPI / JSON Schema) |
| Auditing whether an existing mirror pair still matches | Deciding which layer a test belongs in: `testing-plugin:test-tier-selection` |

## Parameters

- `--project-dir <dir>`: repo root holding the manifest; default the working directory.
- `--manifest <file>`: manifest path relative to the project dir; default `.github/contract-mirrors.tsv`.

## Execution

Execute this setup or audit:

### Step 1: Find the mirrored pairs

Grep both repos for fixture files and for "mirror", "change both", "byte for
byte" in CLAUDE.md, README and test docstrings. For each pair, record which
side **produces** the payload and which **consumes** it, and compare the two
copies byte for byte (fetch the remote file raw and compare). Report any pair already
drifted before adding a check.

### Step 2: Choose the checking repo

Run the check in **one** repo per pair: the consumer, or the repo that appears
in the most pairs. A check on both sides deadlocks, since neither PR can go
green before the other merges. The protocol the check enforces:

1. The counterpart (usually the producer) merges its fixture change first.
2. The checking repo's next run goes red and names the drifted file.
3. Its follow-up PR copies the new fixture and updates its own tests.

Add one line to the counterpart's CLAUDE.md naming the checking repo and this
order, so its contributors know their side lands first.

### Step 3: Write the manifest

`.github/contract-mirrors.tsv` in the checking repo, tab-separated:

```text
# local path	owner/repo	remote path	ref (default main)
tests/fixtures/thread.json	acme/fetcher	tests/fixtures/expected-thread.json
tests/fixtures/issue-body.md	acme/archive	scripts/fixtures/issue-body.md	main
```

Copy `contract-mirrors.sh` into the repo's own scripts directory (the CI
snippet in Step 5 calls it `check-contract-mirrors.sh`) so CI does not depend
on this plugin being installed.

### Step 4: Run it

```bash
bash ${CLAUDE_SKILL_DIR}/scripts/contract-mirrors.sh --project-dir .
```

Output is `=== CONTRACT MIRRORS ===` with `MIRRORS_CHECKED`, `MIRRORS_MATCHED`,
`STATUS=OK|ERROR`, `ISSUE_COUNT` and one `ISSUES` line per problem
(`mirror_drift`, `local_missing`, `fetch_failed`, `bad_manifest_line`,
`manifest_missing`, `nothing_checked`). Exit 1 on any issue.

### Step 5: Wire CI

The default `GITHUB_TOKEN` cannot read another private repo. Mint a read-only
GitHub App token scoped to the counterpart repos:

```yaml
name: "Contracts: Mirror Check"
on:
  pull_request:
  schedule:
    - cron: "17 5 * * *"   # catches a counterpart merge with no PR here
  workflow_dispatch:
permissions:
  contents: read
jobs:
  mirrors:
    runs-on: ubuntu-latest
    timeout-minutes: 5
    steps:
      - uses: actions/checkout@v6.1.0
        with:
          persist-credentials: false
      - id: token
        uses: actions/create-github-app-token@v3.4.0
        with:
          client-id: ${{ vars.APP_CLIENT_ID }}  # app-id is deprecated
          private-key: ${{ secrets.APP_PRIVATE_KEY }}
          owner: acme
          repositories: fetcher,archive
          permission-contents: read
      - run: bash scripts/check-contract-mirrors.sh
        env:
          GH_TOKEN: ${{ steps.token.outputs.token }}
```

The App must be installed on every counterpart repo, or token minting fails
loudly, which is the wanted failure mode. The schedule matters: without it a
counterpart change goes unnoticed until someone opens a PR here.

### Step 6: Report

List each pair (producer, consumer, checking repo), the current match state,
and the files added. Name any pair left unchecked and why.

## When to Graduate to Pact

A mirror proves the two copies are equal, not that each side's code still
honours them; that is what each repo's own fixture tests do. Move to Pact with
a broker (`configure-plugin:configure-api-tests`) when there are more than
three consumers, when teams deploy independently and need `can-i-deploy`, or
when the contract must vary by consumer (provider states per interaction).

## Agentic Optimizations

| Context | Command |
|---|---|
| Audit all mirrors | `bash ${CLAUDE_SKILL_DIR}/scripts/contract-mirrors.sh --project-dir .` |
| Other manifest | `bash ${CLAUDE_SKILL_DIR}/scripts/contract-mirrors.sh --manifest ci/mirrors.tsv` |

## Related

- `configure-plugin:configure-api-tests`: Pact, OpenAPI and schema contracts
- `testing-plugin:test-tier-selection`: contract tests' place in the tiers
- `testing-plugin:test-consult`: whether a seam needs a contract at all
