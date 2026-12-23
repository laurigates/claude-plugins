---
created: 2025-02-03
modified: 2026-12-23
reviewed: 2026-12-23
description: Version badge with build-info tooltip (version, commit, changelog). Use when adding version display to app header/footer for Next.js, Nuxt, SvelteKit, Vite, React, Vue, or Svelte.
allowed-tools: Glob, Grep, Read, Write, Edit, Bash(find *), Bash(node scripts/parse-changelog.mjs *), AskUserQuestion, TodoWrite
args: "[--check-only] [--location <header|footer|custom>]"
argument-hint: "[--check-only] [--location <header|footer|custom>]"
name: components-version-badge
---

# /components:version-badge

Implement a version badge component that displays version number, git commit, and recent changelog in a tooltip.

## When to Use This Skill

| Use this skill when... | Use version-badge-pattern instead when... |
|---|---|
| Adding a version badge end-to-end to an existing app via slash command | Studying the pattern, data flow, and accessibility checklist before adapting it manually |
| You want auto-detection of framework, styling, and UI library with file edits applied | You need full reference implementations for React, Vue 3, Svelte, or plain CSS variants |
| Implementing the default header placement with `--check-only` / `--location` flags | Composing the changelog-parser script and build-pipeline wiring into a custom workflow |

## Context

- Framework config: !`find . -maxdepth 1 \( -name "next.config.*" -o -name "nuxt.config.*" -o -name "svelte.config.*" -o -name "vite.config.*" \)`
- Package manager: !`find . -maxdepth 1 \( -name "package.json" -o -name "bun.lock" -o -name "bun.lockb" -o -name "pnpm-lock.yaml" \)`
- Styling: !`find . -maxdepth 1 \( -name "tailwind.config.*" -o -name "postcss.config.*" \)`
- UI library: !`find . -maxdepth 1 -name "components.json"`
- Changelog: !`find . -maxdepth 1 -name 'CHANGELOG.md'`
- Version: !`find . -maxdepth 1 -name package.json -exec jq -r '.version // "unknown"' {} +`

## Parameters

- `--check-only`: Analyze project and show what would be implemented without making changes
- `--location <header|footer|custom>`: Specify component placement (default: header)

## Overview

This command adds a version display to your application with:

- **Trigger element**: `v1.43.0 | 004ddd9` (version + abbreviated commit)
- **Tooltip**: Full build info (version, commit, timestamp, branch) + recent changelog entries
- **Build-time processing**: Zero runtime overhead

## Tech Stack Detection

Detect the project's tech stack from the values in [Context](#context):

1. **Framework**:
   - Next.js: `next.config.js` or `next.config.mjs` or `next.config.ts`
   - Nuxt: `nuxt.config.ts` or `nuxt.config.js`
   - SvelteKit: `svelte.config.js`
   - Vite + React: `vite.config.*` + React in dependencies
   - Vite + Vue: `vite.config.*` + Vue in dependencies
   - Create React App: `react-scripts` in dependencies
   - Plain React: React in dependencies without specific framework

2. **Styling**:
   - Tailwind CSS: `tailwind.config.*` or `@tailwind` in CSS (v3); `@import "tailwindcss"` in CSS (v4, usually with no config file)
   - CSS Modules: `.module.css` files
   - styled-components: In dependencies
   - Emotion: `@emotion/*` in dependencies
   - Plain CSS: Fallback

3. **UI Library**:
   - shadcn/ui: `components.json` with shadcn config
   - Radix UI: `@radix-ui/*` in dependencies
   - Headless UI: `@headlessui/*` in dependencies
   - None: Use native implementation

## Execution

Execute this version badge implementation workflow:

### Step 1: Analyze project

Read `package.json` to identify dependencies. Check for framework config files, styling configuration, and existing component patterns.

### Step 2: Create changelog parser script

Copy [parse-changelog.mjs](../version-badge-pattern/scripts/parse-changelog.mjs) to `scripts/parse-changelog.mjs` in the project. It prints the last two versions of `CHANGELOG.md` as JSON. Run `node scripts/parse-changelog.mjs CHANGELOG.md` and compare the output with the file; an empty `features` list for a version that has features means the changelog uses another format, so adapt the patterns.

**Change type icons**:
| Type | Icon | Description |
|------|------|-------------|
| feat | sparkles | New feature |
| fix | bug | Bug fix |
| perf | zap | Performance improvement |
| breaking | warning | Breaking change |

**Limits**:
- Max 3 features per version
- Max 2 fixes and 2 other changes per version
- Last 2 versions only

### Step 3: Configure build pipeline

Inject two build-time values, `BUILD_INFO` (`version`, `commit`, `branch`, `buildTime`) and `CHANGELOG` (the script's output), both as JSON strings. Take the complete config from version-badge-pattern:

| Framework | Config |
|-----------|--------|
| Next.js | [next.config.mjs](../version-badge-pattern/REFERENCE.md#nextjs-config-nextconfigmjs) |
| Vite, SvelteKit | [vite.config.ts](../version-badge-pattern/REFERENCE.md#vite-config-viteconfigts). Keep the double `JSON.stringify`: with one, the component receives an object and its `JSON.parse` fails |
| Nuxt, Create React App | [Quick Reference](../version-badge-pattern/SKILL.md#quick-reference) |

### Step 4: Create component

Create the version badge component appropriate for the detected framework:

**Component structure**:
```
src/components/
  version-badge/
    version-badge.tsx     # Main component
    version-badge.css     # Styles (if not using Tailwind)
    index.ts              # Export
```

**Features to implement**:

1. **Trigger display**:
   - Version number from build info
   - Abbreviated commit SHA (7 chars)
   - Subtle styling: `text-[10px] text-muted-foreground` (no opacity modifier; it fails WCAG AA contrast)
   - Hover brightening for affordance
   - Hidden when no build info (local dev)

2. **Tooltip content**:
   - Build Information section with table layout
   - Recent Changes section with categorized items
   - Proper keyboard accessibility

3. **Accessibility**:
   - Focusable button trigger
   - `aria-label` with version info
   - Focus ring styling
   - Both hover and focus trigger tooltip; Escape closes it
   - Screen reader friendly content

### Step 5: Integrate component

Add the component to the appropriate location:

**Common locations**:
- Header/navbar (most common)
- Footer
- Settings page
- About modal

**Default**: Place below the main title in header, for both desktop and mobile nav.

## Component Variants

| Detected stack | Start from |
|----------------|------------|
| React + Tailwind + shadcn/ui | [version-badge-pattern](../version-badge-pattern/SKILL.md#react--tailwind--shadcnui-implementation) |
| React + Tailwind, no UI library | The same component on `radix-ui`'s Tooltip, or a wrapper with the hover, focus and Escape handlers of the Vue variant |
| Vue 3 + Tailwind | [VersionBadge.vue](../version-badge-pattern/REFERENCE.md#vue-3--tailwind-implementation) |
| Svelte 5 + Tailwind | [VersionBadge.svelte](../version-badge-pattern/REFERENCE.md#svelte-5-implementation) |
| No Tailwind | [Plain CSS](../version-badge-pattern/REFERENCE.md#plain-css-implementation) classes on any variant |

## Flags

| Flag | Description |
|------|-------------|
| `--check-only` | Analyze project and show what would be implemented |
| `--location <loc>` | Specify component placement (header, footer, custom) |

## Examples

```bash
# Implement version badge with auto-detection
/components:version-badge

# Check what would be implemented without changes
/components:version-badge --check-only

# Place in footer instead of header
/components:version-badge --location footer
```

## Post-Implementation

After implementing:

1. **Verify build**: Run build command to ensure env vars are set
2. **Test tooltip**: Check hover and keyboard accessibility
3. **Update CI**: Ensure changelog is available during build
4. **Document**: Add note to README about version display feature

## Error Handling

- **No package.json**: Warn and ask for framework specification
- **Unknown framework**: Offer generic implementation or ask user
- **No CHANGELOG.md**: Component works without changelog, shows only build info
- **Existing component**: Ask before overwriting, offer merge strategy

## See Also

- `version-badge-pattern` skill - Detailed pattern documentation
