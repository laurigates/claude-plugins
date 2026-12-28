---
description: "Bun publish to npm. Use when the user wants to release to npm, preview with --dry-run, publish a scoped package with --access public, or enable --provenance signing."
args: "[--dry-run] [--access <level>] [--provenance]"
allowed-tools: Bash(cat package.json *), Bash(jq *), Bash(bun run tsc *), Bash(head *), Bash(bun run build *), Bash(npm pack *), Bash(npm publish *), Bash(npm view *), Read
argument-hint: "[--dry-run] [--access public]"
disable-model-invocation: true
created: 2025-12-21
modified: 2026-12-23
reviewed: 2026-12-23
name: bun-publish
---

# /bun:publish

Publish package to npm registry after building with Bun.

## When to Use This Skill

| Use this skill when... | Use bun-publishing instead when... |
|---|---|
| Executing a single `npm publish` action with the right flags | Looking up broader npm publishing workflow guidance and conventions |
| Previewing a publish with `--dry-run` before releasing | Configuring `publishConfig`, scoped-package access, or provenance setup |
| Releasing a scoped package with `--access public` | No skill needed when you need to produce build artifacts before publishing |
| Enabling supply-chain `--provenance` signing on a release | Use bun-lockfile-update when bumping dependencies before a release |

## Parameters

- `--dry-run`: Preview publish without executing
- `--access`: Access level (`public` or `restricted`)
- `--provenance`: Enable supply chain provenance signing

## Context

Detect package configuration:
```bash
cat package.json | jq '{name, version, publishConfig, bin, files, scripts: {prepublishOnly: .scripts.prepublishOnly}}'
```

## Execution

### Pre-publish Validation

```bash
# Type check
bun run tsc --noEmit 2>&1 | head -20

# Build
bun run build

# Verify tarball contents
npm pack --dry-run
```

### Publish

Run the dry run first, and publish only after the user has seen its file list:

```bash
npm publish --dry-run
npm publish
```

Add to both commands the flags that apply:

| Flag | When |
|---|---|
| `--access public` or `--access restricted` | The caller passed `--access`, or see [Scoped Package Detection](#scoped-package-detection) |
| `--provenance` | The caller passed it, and this runs in GitHub Actions or GitLab CI. It fails on a local machine |
| `--tag next` | The version is a prerelease such as `2.0.0-beta.1` |

`npm publish` does not rewrite `workspace:` or `catalog:` versions, so a package
that uses them breaks for its users. Publish that one with `bun publish`, which
resolves them but cannot create provenance.

## Scoped Package Detection

A new package whose name starts with `@` is restricted unless told otherwise. If
neither `--access` nor `publishConfig.access` says which, ask the user before the
first publish: `public` makes the code readable by anyone.

## Post-publish

1. Display published version: `npm view <package> version`
2. Show installation command: `npm install <package>`
3. Link to npm package page

## Error Handling

**402 Payment Required:**
- npm tried to publish a scoped package as private, which needs a paid plan
- If it is meant to be public, add `publishConfig.access: "public"` to package.json

**Missing authentication:**
- Ask the user to run `npm login`; publishing also asks them for a second factor
- In CI use trusted publishing: `bun-publishing` has the workflow
