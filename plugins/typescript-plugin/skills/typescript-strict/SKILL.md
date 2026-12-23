---
created: 2025-12-16
modified: 2026-12-22
reviewed: 2026-12-22
name: typescript-strict
description: "TypeScript strict mode: tsconfig.json, strict flags, Bundler/NodeNext moduleResolution, verbatimModuleSyntax. Use when setting up TS or migrating to stricter type safety."
user-invocable: false
allowed-tools: Glob, Grep, Read, Bash(bunx tsc *), Bash(grep *), Bash(tsc *), Bash(sort *), Bash(uniq *), Edit, Write, TodoWrite, WebFetch, WebSearch
---

# TypeScript Strict Mode

Strict `tsconfig.json` setup for TypeScript 6 and 7. Checked against 7.1.

**`strict` is on by default since TypeScript 6.** A config written for 5.x can
fail outright: see [Options TypeScript 7 rejects](#options-typescript-7-rejects)
before reusing one.

## When to Use This Skill

| Use this skill when... | Use the sibling instead when... |
|---|---|
| Writing or tightening `tsconfig.json` | Debugging a running program → `typescript-debugging` |
| Choosing `Bundler` or `NodeNext` resolution | Typing `Temporal` dates → `typescript-temporal` |
| Moving a 5.x config to TypeScript 6 or 7 | Lint rules, not compiler checks → `biome-tooling` |

## Recommended tsconfig.json

For an app a bundler builds (Vite, Bun, webpack):

```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noPropertyAccessFromIndexSignature": true,
    "noFallthroughCasesInSwitch": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,

    "module": "ESNext",
    "moduleResolution": "Bundler",
    "verbatimModuleSyntax": true,
    "isolatedModules": true,

    "target": "ES2023",
    "lib": ["ES2023", "DOM", "DOM.Iterable"],
    "types": [],
    "noEmit": true,
    "skipLibCheck": true
  },
  "include": ["src/**/*"]
}
```

A Node.js library that emits needs `NodeNext` and an explicit `rootDir`; that
template is in [REFERENCE.md](REFERENCE.md#nodejs-library-nodenext).

**`types` is not automatic.** Since TypeScript 6 installed `@types/*` packages
are not included by themselves. List the globals you need, for example
`"types": ["node"]`, or `process` fails with `Cannot find name 'process'`.

## What `strict` Covers

`noImplicitAny`, `strictNullChecks`, `strictFunctionTypes`,
`strictBindCallApply`, `strictBuiltinIteratorReturn`,
`strictPropertyInitialization`, `noImplicitThis` and
`useUnknownInCatchVariables`.

These are separate and worth adding:

| Flag | Effect |
|------|--------|
| `noUncheckedIndexedAccess` | `record[key]` and `array[i]` are `T \| undefined` |
| `exactOptionalPropertyTypes` | `age?: number` does not accept an explicit `undefined` |
| `noImplicitOverride` | An overriding method needs `override` |
| `noPropertyAccessFromIndexSignature` | Index-signature keys need `obj['key']` |
| `noFallthroughCasesInSwitch` | A non-empty `case` must end in `break`, `return` or `throw` |
| `erasableSyntaxOnly` | Rejects `enum`, runtime `namespace` and parameter properties, which Node's type stripping cannot run |

```typescript
const users: Record<string, User> = {};
const user = users['john'];  // User | undefined with noUncheckedIndexedAccess
if (user) console.log(user.name);
```

## Module Resolution

| Setting | Use for | Relative imports |
|---------|---------|------------------|
| `module: ESNext`, `moduleResolution: Bundler` | Vite, webpack, Bun | No extension needed |
| `module: NodeNext` (resolution follows it) | Code Node.js runs, and published libraries | `./utils.js`, even for a `.ts` source |

To write `./utils.ts` instead, set `allowImportingTsExtensions` with `noEmit`,
or `rewriteRelativeImportExtensions` when emitting, which turns the extension
into `.js`.

## verbatimModuleSyntax

Imports are emitted as written, so a type must be imported as one:

```typescript
import type { User } from './types';
import { fetchUser, type User } from './api';
```

It replaced `importsNotUsedAsValues` and `preserveValueImports`.

## Options TypeScript 7 Rejects

Each of these is a hard error, not a warning:

| In a 5.x config | Do this |
|---|---|
| `"esModuleInterop": false`, `"allowSyntheticDefaultImports": false` | Delete the line; both are always on |
| `"alwaysStrict": false` | Delete the line |
| `"baseUrl": "."` | Delete it and make `paths` targets relative: `"@/*": ["./src/*"]` |
| `"moduleResolution": "node"` or `"node10"` | `Bundler` or `NodeNext` |
| `"target": "ES5"` | `ES2015` or later; let a bundler go lower |
| `import x from './x.json' assert { type: 'json' }` | `with { type: 'json' }` |
| `outDir` without `rootDir`, sources in `src/` | Add `"rootDir": "./src"` |

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Check the project | `bunx tsc --noEmit` |
| One error per line, no colour | `bunx tsc --noEmit --pretty false` |
| Files the project includes | `bunx tsc --listFilesOnly` |
| Resolved config | `bunx tsc --showConfig` |
| Why an import does not resolve | `bunx tsc --noEmit --traceResolution` |

**Do not pass a file to `tsc` to check only that file.** With a `tsconfig.json`
present TypeScript 7 stops with TS5112, and `--ignoreConfig` checks the file
under default options instead of yours. Check the project and filter the output:
`bunx tsc --noEmit --pretty false | grep '^src/utils.ts'`.

Full templates, an example per flag, and the migration order:
[REFERENCE.md](REFERENCE.md).

## References

- TSConfig reference: https://www.typescriptlang.org/tsconfig
- Module resolution: https://www.typescriptlang.org/docs/handbook/modules/reference.html
