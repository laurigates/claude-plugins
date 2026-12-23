# Knip Dead Code Detection - Reference

Plugins, ignores, monorepos, CI and troubleshooting for
[SKILL.md](SKILL.md).

## Plugins

Knip enables a plugin when it finds the tool in `package.json`, reads that
tool's config file, and adds its entry points. There are plugins for Next.js,
Nuxt, Astro, SvelteKit, Remix, Vite, Vitest, Jest, Playwright, Cypress, ESLint,
Biome, Storybook, GitHub Actions, Husky and about 150 more
([list](https://knip.dev/reference/plugins)).

Override a plugin only when it misses a file. The given `entry` replaces the
plugin's own patterns:

```typescript
// knip.ts
import type { KnipConfig } from 'knip';

const config: KnipConfig = {
  vitest: {
    entry: ['src/**/*.spec.ts', 'test/setup.ts'],
  },
  eslint: false, // turn a plugin off
};

export default config;
```

`--debug` prints the plugins that ran and the entry files each one added.

## Ignoring Issues

From narrowest to widest. Prefer the first one that works:

| Option | Hides |
|---|---|
| `/** @public */` on the export | That export |
| `ignoreIssues: { "src/generated/*.ts": ["exports", "types"] }` | Those issue types in those files |
| `ignoreExportsUsedInFile: true` | Exports used elsewhere in their own file |
| `ignoreDependencies: ["pkg", "@acme/.+"]` | Packages, by exact name or regular expression |
| `ignoreBinaries: ["docker"]` | Commands that no package provides |
| `ignoreFiles: ["src/legacy/**"]` | "Unused file" for those files; their other issues still show |
| `ignore: ["src/generated/**"]` | Every issue in those files |

`ignoreExportsUsedInFile` also takes an object to limit it to kinds:

```json
{
  "ignoreExportsUsedInFile": { "interface": true, "type": true }
}
```

`"rules": { "types": "warn" }` keeps an issue type in the report without
failing the run.

## Libraries

Exports of an entry file are the public API and are not reported.
`--include-entry-exports` reports them too, which suits a private package that
only this repository consumes.

## Monorepos

Knip reads workspaces from the package manager. Configure a workspace only
where the defaults are wrong, and give the root its own `"."` entry:

```json
{
  "workspaces": {
    ".": {
      "entry": ["scripts/*.ts"]
    },
    "packages/*": {
      "project": ["src/**/*.ts"]
    },
    "packages/api": {
      "entry": ["src/server.ts"]
    }
  },
  "ignoreWorkspaces": ["packages/deprecated"]
}
```

With a `workspaces` key, `entry` and `project` at the top level are ignored:
move them under `"."`.

`--strict` makes each workspace declare its own dependencies instead of relying
on the root's.

## CI/CD Integration

### GitHub Actions

```yaml
name: Knip
on:
  push:
    branches: [main]
  pull_request:

jobs:
  knip:
    name: Check for unused code
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - uses: oven-sh/setup-bun@v2.2.0
        with:
          bun-version: latest

      - name: Install dependencies
        run: bun install --frozen-lockfile

      - name: Run Knip
        run: bunx knip --reporter github-actions
```

Any issue exits 1; `--max-issues N` allows N of them.

### Adopting it in a codebase with existing findings

```bash
bunx knip --suppress-all          # writes .knip-suppressions.json; commit it
bunx knip                         # exits 0, and 1 on anything new
bunx knip --prune-suppressions    # after a cleanup, drop entries that no longer apply
bunx knip --check-suppressions    # in CI: fail when the file is out of date
```

### Pre-commit Hook

Knip reads the whole project, so run it on push rather than on every commit:

```yaml
# .pre-commit-config.yaml
repos:
  - repo: local
    hooks:
      - id: knip
        name: Knip
        entry: bunx knip
        language: system
        pass_filenames: false
        stages: [pre-push]
```

## Troubleshooting

### Files reported unused that are used

Something loads them outside static imports: a script, a worker, a framework
convention, a glob import. Trace first, then add the loading file as an `entry`:

```bash
bunx knip --trace-file src/worker.ts
bunx knip --debug
```

### A dependency reported unused that is needed

- Used in a config file: check that the tool's plugin is enabled (`--debug`).
- A peer dependency of another package: add it to `ignoreDependencies`.
- `@types/x` with no `x` import left: it really is unused.

### Unused Re-exports Appear After Upgrading to knip 6.28+

Before 6.28, `ignoreExportsUsedInFile: true` also hid unused barrel re-exports
(`export { x } from "./y"`) as a side effect. [6.28.0](https://github.com/webpro-nl/knip/releases/tag/knip%406.28.0)
reports them ("Report unused re-exports when ignoreExportsUsedInFile is set",
#1895). A lockfile bump can therefore turn a green check red with a large batch
of findings, all in `index.ts` barrels (observed: 138 at once). These are real
findings, not a config regression. Remove the unused names from the barrels
instead of loosening the config.

### Slow runs

`--cache` reuses results between runs and `--performance` shows where the time
goes. A `project` pattern that reaches build output is the usual cause.
