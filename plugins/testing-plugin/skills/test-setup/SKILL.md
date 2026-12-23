---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
allowed-tools: Read, Write, Edit, Bash(pip install *), Bash(npm install *), Bash(pre-commit *), Bash(pytest *), Bash(npm test *), Bash(git *), TodoWrite, Skill
description: "Configure testing infrastructure with CI/CD. Use when setting up tests, scaffolding test dirs, adding pre-commit hooks, GitHub Actions workflows, Codecov, or coverage badges."
args: "[--coverage] [--ci <github|gitlab|circleci>]"
argument-hint: "[--coverage] [--ci <github|gitlab|circleci>]"
name: test-setup
---

## When to Use This Skill

| Use this skill when... | Use test-consult instead when... |
|---|---|
| Scaffolding test directories and pre-commit hooks for a new project | Asking "how should we test X?" before any setup |
| Wiring up a CI workflow with coverage reporting | Diagnosing flaky tests in an established suite |
| Adding test/coverage badges to the README | Choosing the right framework for a tech stack |
| Migrating an existing project to a standard test layout | Running the actual tests (use test-run or test-full) |

## Context

- Package files: !`find . -maxdepth 1 \( -name "package.json" -o -name "pyproject.toml" -o -name "setup.py" -o -name "go.mod" -o -name "Cargo.toml" \) -type f`
- Test config: !`find . -maxdepth 1 \( -name "pytest.ini" -o -name "jest.config.*" -o -name "vitest.config.*" -o -name ".mocharc.*" \) -type f`
- Pre-commit config: !`find . -maxdepth 1 -name ".pre-commit-config.yaml" -type f`
- GitHub Actions: !`find . -maxdepth 3 -path '*/.github/workflows/*' -type f \( -name "*.yml" -o -name "*.yaml" \)`

## Your task

### 1. Pre-commit Setup
- Install pre-commit if needed: `pip install pre-commit`
- Create/update `.pre-commit-config.yaml` with language-specific hooks
- Install hooks: `pre-commit install`
- Test with: `pre-commit run --all-files`

### 2. Test Structure
- Create test directories: `tests/unit`, `tests/integration`, `tests/e2e`
- Shape the suite as a pyramid: many unit tests, fewer integration tests
  (one boundary each), a few E2E tests for critical journeys only. Edge cases
  and error handling go in the lowest tier that can see them
  (`testing-plugin:test-tier-selection`)
- Use the Skill tool: `/test:run` to verify test execution
- Use the Skill tool: `/code:lint` to ensure test code quality

### 3. GitHub Actions
- Create `.github/workflows/test.yml` as a staged pipeline: `unit` on every
  push, `integration` (with contract tests) after it, `e2e` on `main` and
  before deploy. Copy the canonical shape from `configure-plugin:ci-workflows`
  (Test workflow) and give each tier its own script (`test:unit`,
  `test:integration`, `test:e2e`) so it also runs alone locally
- Add a version matrix to the `unit` stage only, where it is cheap
- Add coverage reporting with Codecov integration on the `unit` stage
- Configure GitHub Pages for coverage reports

### 4. Documentation
- Set up documentation generation (Sphinx/TypeDoc/godoc)
- Create `.github/workflows/docs.yml` for auto-generation
- Deploy docs to GitHub Pages

### 5. Badges
- Add test and coverage badges to README
