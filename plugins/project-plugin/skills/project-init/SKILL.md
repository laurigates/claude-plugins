---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
allowed-tools: Read, Write, Bash(mkdir *), Bash(ls *), Bash(git init *), Bash(git config *), Bash(gh repo create *), Bash(which *), Bash(pwd *), Bash(pre-commit install *), Skill(git-plugin:git-commit *), Skill(tools-plugin:deps-install *), TodoWrite
args: <project-name> [project-type] [--github] [--private | --public]
argument-hint: <project-name> [project-type] [--github] [--private | --public]
disable-model-invocation: true
description: Scaffold a new project with base structure (git, README, LICENSE, CI, pre-commit). Use when starting a new project, initializing a repo, or bootstrapping Python/Node/Rust/Go.
name: project-init
---

# /project:init

## When to Use This Skill

| Use this skill when... | Use project-discovery instead when... |
|---|---|
| Scaffolding a brand-new project from scratch (src/tests/docs, README, CI) | Working in an existing repo that already has structure |
| Bootstrapping a Python/Node/Rust/Go codebase with universal base layout | Use project-continue instead when picking up work in an established project |
| Creating a matching GitHub repository alongside the local skeleton | Use `session-plugin:session-distill` instead when extracting patterns from existing work |

## Context

- Current directory: !`pwd`

The git identity and `gh` are probed in the body: both probes exit 1 when the
value is missing, and a failing Context command aborts the skill.

## Parameters

Parse these from `$ARGUMENTS`; the flags can stand anywhere after the name:

- `<project-name>` (required): ask for it when it is missing
- `[project-type]`: python, node, rust, go or generic (default)
- `--github`: also create a GitHub repository and push the first commit to it. The repository is private unless `--public` is passed
- `--public`: make that repository public, so anyone can read the pushed code
- `--private`: make it private; the same as the default. It wins when both are passed

Write the parsed name in place of `<project-name>` in every command and file.

## GitHub CLI Availability

Run this check first, via the **Bash tool** — `which gh`:

| Result | Report to the user | Effect on `--github` |
|---|---|---|
| exit 0, prints a path | `GitHub CLI: available (<path>)` | repo creation proceeds |
| exit 1, no output | `GitHub CLI: not installed — install from https://cli.github.com/` | skip repo creation, scaffold locally, and say so |

Report the outcome either way — the availability answer is part of the skill's
output, not an internal detail.

Run `git config user.name` the same way. When it prints nothing, tell the user to
set `user.name` and `user.email` before the initial commit.

## Base Project Structure

Create universal project structure that all projects need:

### 1. Core Directories
```bash
mkdir -p <project-name>/src <project-name>/tests <project-name>/docs <project-name>/.github/workflows
```

If the directory already exists and is not empty (`ls -A <project-name>`), stop and
ask before writing into it. Create every file in `<project-name>/`.

### 2. Git Setup
```bash
git init -b main <project-name>
```

### 3. Base Documentation

**README.md:**
```markdown
# <project-name>

## Description
[Project description]

## Installation
See [Installation Guide](docs/installation.md)

## Usage
See [Usage Guide](docs/usage.md)

## Development
See [Development Guide](docs/development.md)

## License
MIT
```

**LICENSE:**
Create standard MIT license file

**.gitignore:**
Create with common patterns for all languages

### 4. EditorConfig
**.editorconfig:**
```ini
root = true

[*]
indent_style = space
indent_size = 2
end_of_line = lf
charset = utf-8
trim_trailing_whitespace = true
insert_final_newline = true

[*.{py,rs,go}]
indent_size = 4

[*.md]
trim_trailing_whitespace = false
```

### 5. Pre-commit Base Config
**.pre-commit-config.yaml:**
```yaml
repos:
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v6.0.0
    hooks:
      - id: trailing-whitespace
      - id: end-of-file-fixer
      - id: check-yaml
      - id: check-json
      - id: check-merge-conflict
      - id: detect-private-key
```

### 6. GitHub Actions Base

**.github/workflows/ci.yml:**
```yaml
name: CI

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

jobs:
  lint:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7.0.1
      - name: Run linters
        run: echo "Linting step - configure based on project type"

  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7.0.1
      - name: Run tests
        run: echo "Testing step - configure based on project type"
```

### 7. Makefile Base

Create a Makefile with placeholder targets:
```makefile
.PHONY: help install test lint format clean

help:
	@echo "Available commands:"
	@echo "  make install - Install dependencies"
	@echo "  make test    - Run tests"
	@echo "  make lint    - Run linters"
	@echo "  make format  - Format code"
	@echo "  make clean   - Clean build artifacts"

install:
	@echo "Installing dependencies..."

test:
	@echo "Running tests..."

lint:
	@echo "Running linters..."

format:
	@echo "Formatting code..."

clean:
	@echo "Cleaning..."
```

## Language-Specific Setup

Base init creates the universal structure only. Language-specific tooling
(package manager, linters/formatters, test framework, Dockerfile) is applied
afterwards with the `configure-plugin` skills — see that plugin's README for the
current skill list. Do not rely on a single bootstrap command; layer the
configure skills you actually need.

## Final Steps

1. Change into the project with `cd <project-name>` and stay there, so that the commit lands in the new repository. Then initialize the git hooks: `pre-commit install`. If `pre-commit` is not installed, say so and continue
2. Make the initial commit: invoke `git-plugin:git-commit` via the Skill tool for "Initial project structure"
3. Create the GitHub repository, when `--github` was passed
4. Install dependencies, when the project type has any: invoke `tools-plugin:deps-install` via the Skill tool
5. Tell the user that the CI and Makefile steps are placeholders until they are configured for the project type

If one of the two plugins is not installed, do that step directly.

## GitHub Repository Creation

**Run this section only when the caller passed `--github`.** When the flag is
absent, the scaffold stays local. When `gh` is unavailable, report that repo
creation was skipped plus the install link.

Pass exactly one visibility flag: `--private`, or `--public` only when the caller
passed `--public` without `--private`. Never infer `--public` from anything else, and
name the visibility in the report. `--source` takes the absolute path, because the
shell is already inside the project. Run it after the initial commit, which `--push`
needs:

```bash
gh repo create <project-name> --private --source "<absolute path of the project>" --remote origin --push
```

## Next Steps Suggestions

Suggest relevant commands based on project type:
- `/test:setup` - Set up testing infrastructure
- `/git:pr` - Create first PR
