---
name: version-badge-pattern
description: Version badge UI showing build version, git commit, and changelog in a tooltip. Use when adding version visibility for support or debugging. Works with React, Vue, Svelte, and JS.
user-invocable: false
allowed-tools: Read, Write, Edit, Grep, Glob, Bash(node scripts/parse-changelog.mjs *), TodoWrite
created: 2025-02-03
modified: 2026-12-23
reviewed: 2026-12-23
---

# Version Badge Pattern

A reusable UI pattern for displaying application version with build metadata and recent changes.

## When to Use This Skill

| Use this skill when... | Use alternative when... |
|------------------------|------------------------|
| Adding version display to app header/footer | Just need version in package.json |
| Want tooltip with changelog info | Only need static version text |
| Need accessible, keyboard-navigable version info | Building a non-interactive display |
| Implementing across React/Vue/Svelte | Using server-rendered only (no JS) |

## Pattern Overview

A trigger (`v1.43.0|004ddd9`) stays visible in the header; hover or focus opens a tooltip with build information and recent changes. Layout diagram: [REFERENCE.md](REFERENCE.md#pattern-overview).

## Data Flow

```text
CHANGELOG.md → parse-changelog.mjs → ENV_VAR → Component
package.json version ─────────────────────┘
commit SHA from git ──────────────────────┘
```

## Build Script

Copy [scripts/parse-changelog.mjs](scripts/parse-changelog.mjs) into the project's `scripts/` directory. It reads a release-please / conventional-changelog `CHANGELOG.md` and prints a JSON array of the last two versions:

```json
[{"version":"1.43.0","features":[{"type":"feat","icon":"sparkles","description":"api: add search"}],"fixes":[],"other":[]}]
```

The change type comes from the section heading (`### Features`); the bold text in `* **api:** …` is the commit scope. For another changelog format, adapt `SECTIONS` and the two heading patterns, then compare the output of `node scripts/parse-changelog.mjs CHANGELOG.md` with the file.

## React + Tailwind + shadcn/ui Implementation

### Component: `components/version-badge.tsx`

```tsx
'use client';

import { useMemo } from 'react';
import {
  Tooltip,
  TooltipContent,
  TooltipProvider,
  TooltipTrigger,
} from '@/components/ui/tooltip';
import { cn } from '@/lib/utils';

interface BuildInfo {
  version: string;
  commit: string;
  branch: string;
  buildTime: string;
}

interface ChangeEntry {
  type: string;
  icon: string;
  description: string;
}

interface VersionEntry {
  version: string;
  features: ChangeEntry[];
  fixes: ChangeEntry[];
  other: ChangeEntry[];
}

const ICON_MAP: Record<string, string> = {
  sparkles: '✨',
  bug: '🐛',
  zap: '⚡',
  warning: '⚠️',
  recycle: '♻️',
  book: '📖',
};

function getIcon(iconName: string): string {
  return ICON_MAP[iconName] || '•';
}

export function VersionBadge() {
  const buildInfo = useMemo<BuildInfo | null>(() => {
    try {
      const raw = process.env.NEXT_PUBLIC_BUILD_INFO;
      return raw ? JSON.parse(raw) : null;
    } catch {
      return null;
    }
  }, []);

  const changelog = useMemo<VersionEntry[]>(() => {
    try {
      const raw = process.env.NEXT_PUBLIC_CHANGELOG;
      return raw ? JSON.parse(raw) : [];
    } catch {
      return [];
    }
  }, []);

  if (!buildInfo?.version || buildInfo.version === 'dev') {
    return null;
  }

  const shortCommit = buildInfo.commit?.slice(0, 7) || 'unknown';
  const formattedDate = buildInfo.buildTime
    ? new Date(buildInfo.buildTime).toLocaleString('en-US', {
        month: 'short',
        day: 'numeric',
        year: 'numeric',
        hour: 'numeric',
        minute: '2-digit',
        timeZoneName: 'short',
      })
    : 'Unknown';

  return (
    <TooltipProvider>
      <Tooltip delayDuration={300}>
        <TooltipTrigger asChild>
          <button
            type="button"
            className={cn(
              'text-[10px] text-muted-foreground',
              'hover:text-foreground transition-colors',
              'focus:outline-none focus:ring-1 focus:ring-ring focus:ring-offset-1',
              'rounded px-1'
            )}
            aria-label={`Version ${buildInfo.version}, commit ${shortCommit}`}
          >
            v{buildInfo.version} | {shortCommit}
          </button>
        </TooltipTrigger>
        <TooltipContent
          side="bottom"
          align="end"
          className="w-72 border bg-popover p-0 text-popover-foreground"
        >
          <div className="p-3 space-y-3">
            {/* Build Information */}
            <div>
              <h4 className="text-xs font-semibold mb-2">Build Information</h4>
              <dl className="grid grid-cols-[auto_1fr] gap-x-3 gap-y-1 text-xs">
                <dt className="text-muted-foreground">Version</dt>
                <dd className="font-mono">{buildInfo.version}</dd>
                <dt className="text-muted-foreground">Commit</dt>
                <dd className="font-mono truncate" title={buildInfo.commit}>
                  {buildInfo.commit}
                </dd>
                <dt className="text-muted-foreground">Built</dt>
                <dd>{formattedDate}</dd>
                {buildInfo.branch && (
                  <>
                    <dt className="text-muted-foreground">Branch</dt>
                    <dd className="font-mono">{buildInfo.branch}</dd>
                  </>
                )}
              </dl>
            </div>

            {/* Recent Changes */}
            {changelog.length > 0 && (
              <div className="border-t pt-3">
                <h4 className="text-xs font-semibold mb-2">Recent Changes</h4>
                <div className="space-y-2">
                  {changelog.map((version) => (
                    <div key={version.version}>
                      <div className="text-xs font-medium text-muted-foreground mb-1">
                        v{version.version}
                      </div>
                      <ul className="space-y-0.5 text-xs">
                        {[...version.features, ...version.fixes, ...version.other].map(
                          (change, idx) => (
                            <li key={idx} className="flex gap-1.5">
                              <span>{getIcon(change.icon)}</span>
                              <span className="line-clamp-1">{change.description}</span>
                            </li>
                          )
                        )}
                      </ul>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>
        </TooltipContent>
      </Tooltip>
    </TooltipProvider>
  );
}
```

`bg-popover` replaces shadcn's inverted default (`bg-foreground`), against which the muted labels are hard to read. In a shadcn project built on Base UI (`@base-ui/react` in dependencies), drop `delayDuration` and write the trigger as `<TooltipTrigger render={<button … />}>` instead of `asChild`.

### Next.js Config

Inject `NEXT_PUBLIC_BUILD_INFO` and `NEXT_PUBLIC_CHANGELOG` at build time from `next.config.mjs`: [REFERENCE.md](REFERENCE.md#nextjs-config-nextconfigmjs).

For Vue 3, Svelte, and plain CSS implementations, as well as accessibility checklist, see [REFERENCE.md](REFERENCE.md).

## Agentic Optimizations

| Context | Action |
|---------|--------|
| Quick implementation | Use `/components:version-badge` command |
| Check compatibility | `/components:version-badge --check-only` |
| Custom placement | `/components:version-badge --location footer` |

## Quick Reference

| Framework | Where the values are set | How the component reads them |
|-----------|-------------------------|------------------------------|
| Next.js | `env` in `next.config.mjs` | `process.env.NEXT_PUBLIC_*` |
| Vite (React, Vue, Svelte) and SvelteKit | `define` in `vite.config.ts` | `import.meta.env.VITE_*` |
| Nuxt | `runtimeConfig.public` in `nuxt.config.ts` | `useRuntimeConfig().public` |
| Create React App | `REACT_APP_*` variables in the shell that runs the build | `process.env.REACT_APP_*` |
