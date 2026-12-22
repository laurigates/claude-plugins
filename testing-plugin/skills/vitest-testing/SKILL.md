---
created: 2025-12-16
modified: 2026-12-22
reviewed: 2026-12-22
name: vitest-testing
description: "Vitest test runner — Vite-native, ESM, watch/UI mode, coverage, mocking, snapshots. Use when setting up tests for Vite projects, migrating from Jest, or needing fast execution."
user-invocable: false
allowed-tools: Glob, Grep, Read, Bash(bunx vitest *), Edit, Write, TodoWrite, WebFetch, WebSearch
---

# Vitest Testing

Vitest runs tests through Vite: it reuses the project's Vite config and offers an API close to Jest's. Examples target Vitest **5** (Node 22.12+, Vite 6.4+).

## When to Use This Skill

| Use this skill when... | Use another skill instead when... |
|------------------------|----------------------------------|
| Setting up or configuring Vitest | Writing E2E browser tests (use playwright-testing) |
| Writing unit/integration tests in TS/JS | Testing Python code (use python-testing) |
| Migrating from Jest to Vitest | Analyzing test quality (use test-quality-analysis) |
| Configuring coverage thresholds | Generating property-based tests (use property-based-testing) |
| Using mocks, spies, or fake timers | Validating test effectiveness (use mutation-testing) |

## Core Expertise

- **Vite-native**: Reuses Vite config, transforms, and plugins
- **Watch mode**: Reruns only the tests a change affects
- **Jest-like API**: Mocks behave differently in places (see REFERENCE.md § Migration from Jest)
- **TypeScript**: First-class TypeScript support
- **ESM**: Native ESM support
- **jsdom DOM tests**: and the assertions that silently lie under it (see below)

## Installation

```bash
bun add --dev vitest
bun add --dev @vitest/coverage-v8      # Coverage (recommended)
bun add --dev happy-dom                # DOM testing (optional)
bunx vitest --version                  # Verify
```

## Upgrading to 5

| Before | Vitest 5 |
|--------|----------|
| `import { bench } from 'vitest'` | `test('x', async ({ bench }) => { await bench('x', fn).run() })` |
| `vi.mock()` inside `describe` or `test` | Throws. Move it to the top level, or use `vi.doMock()` |
| Unawaited `expect(p).resolves` / `.rejects` | Fails the test. Add `await` |
| `-t 'suite test'` | Names are joined with ` > `: `-t 'suite > test'` |
| `--reporter=json` / `junit` printed to stdout | Writes `.vitest/json/output.json` / `.vitest/junit/output.xml`. Set `outputFile` to choose |
| Mock calls carried over between tests | `clearMocks` is on by default |
| `vitest` found a parent directory's config | Pass `--config ../vitest.config.ts` |

## Configuration (vitest.config.ts)

```typescript
import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    globals: true,
    environment: 'node',
  },
});
```

## Essential Commands

```bash
bunx vitest                            # Watch mode (default)
bunx vitest run                        # Run once (CI mode)
bunx vitest run --coverage             # With coverage
bunx vitest run src/utils.test.ts      # Specific file
bunx vitest run -t "should add numbers"  # Filter by name
bunx vitest related --run src/utils.ts # Tests that import this file
bunx vitest run --changed              # Tests affected by uncommitted changes
bunx vitest run --lastFailed           # Only what failed last time
bunx vitest run -u                     # Update snapshots
bunx vitest bench                      # Benchmarks (*.bench.ts)
bunx vitest --ui                       # UI mode
```

## Writing Tests

### Basic Test Structure

```typescript
import { describe, it, expect } from 'vitest';
import { add, multiply } from './math';

describe('math utils', () => {
  it('should add two numbers', () => {
    expect(add(2, 3)).toBe(5);
  });

  it('should multiply two numbers', () => {
    expect(multiply(2, 3)).toBe(6);
  });
});
```

### Key Assertions

| Assertion | Description |
|-----------|-------------|
| `toBe(value)` | Strict equality |
| `toEqual(value)` | Deep equality |
| `toStrictEqual(value)` | Deep strict equality |
| `toBeTruthy()` / `toBeFalsy()` | Truthiness |
| `toBeNull()` / `toBeUndefined()` | Null checks |
| `toBeGreaterThan(n)` / `toBeLessThan(n)` | Numeric comparison |
| `toBeCloseTo(n)` | Float comparison |
| `toMatch(regex)` / `toContain(str)` | String matching |
| `toHaveLength(n)` | Array/string length |
| `toHaveProperty(key)` | Object property |
| `toMatchObject(obj)` | Partial object match |
| `toThrow(msg)` | Error throwing |

### Async Tests

```typescript
test('async test', async () => {
  const data = await fetchData();
  expect(data).toBe('expected');
});

test('promise resolves', async () => {
  await expect(fetchData()).resolves.toBe('expected');
});

test('promise rejects', async () => {
  await expect(fetchBadData()).rejects.toThrow('error');
});
```

## DOM tests under jsdom — assertions that lie

`environment: 'jsdom'` gives you a DOM without a **layout engine**, and its CSS
parser is narrower than a browser's. Several natural-looking assertions are
therefore *vacuous*: they pass against the very bug they were written to catch,
and read as coverage so nobody looks again.

| Trap | Why it passes against the bug | Assert instead |
|---|---|---|
| `el.style.overflowY` for a style set by a stylesheet | Inline style is empty; the declaration lives in a class rule | `getComputedStyle(el).overflowY` — jsdom **does** resolve injected `<style>` rules |
| `getComputedStyle(el).width` for `min()` / `calc()` values | jsdom's parser silently **drops** the whole declaration, reporting `""`/`0` either way | the stylesheet **source text**, or defer to a real browser |
| Anything about size or position | `getBoundingClientRect()` is all zeros; there is no layout | a real-browser tier |
| Asserting right after clicking something that renders `async` | The panel is still empty, so "no bad element found" is trivially true | flush (`await new Promise(r => setTimeout(r, 0))`), then assert the container is **non-empty** *before* the real check |

Also: `Element.prototype.scrollIntoView` **does not exist** in jsdom, so any code
path that centres an element throws on mount. Stub it (`Element.prototype.scrollIntoView = () => {}`)
— that is a harness gap, not a behaviour change.

And never write a conditional assertion:

```typescript
// Passes silently in exactly the case it was meant to catch — a renamed class.
if (found.length === 1) expect(found[0].textContent).toMatch(/x/);

// Assert unconditionally.
expect(found).toHaveLength(1);
expect(found[0].textContent).toMatch(/x/);
```

### Make it fail on purpose

A regression test that has never failed has not been shown to test anything.
Before trusting one, force red and **read the message**:

- Fix in this package → revert the fix in place, confirm red *for the right
  reason*, restore.
- Cross-package suite → re-pin the dependency to the release **before** the fix,
  confirm red, restore the pin.

Record the observed failure output in the PR body. "It goes red" is a claim; the
message is the evidence.

### Loading a sibling package's source for a real integration test

When a defect is a property of **two packages together**, testing each against a
stand-in keeps both green while the pair is broken. To load a sibling's real
source:

1. depend on it pinned to a **release tag** (e.g. a git dependency), so the suite
   tests a published artifact rather than a moving branch;
2. add it to `server.deps.inline` — vitest externalizes `node_modules` by default
   and would hand Node raw TypeScript:

```typescript
export default defineConfig({
  test: { server: { deps: { inline: [/sibling-package/] } } },
});
```

3. export the host's real entry point, so the suite drives the actual code path
   rather than a per-unit seam where the bug cannot appear.

## Mocking (Essential Patterns)

```typescript
import { vi, test, expect } from 'vitest';

// Mock function
const mockFn = vi.fn();
mockFn.mockReturnValue(42);

// Mock module
vi.mock('./api', () => ({
  fetchUser: vi.fn(() => Promise.resolve({ id: 1, name: 'John' })),
}));

// Mock timers
vi.useFakeTimers();
vi.advanceTimersByTime(1000);
vi.useRealTimers(); // restoreAllMocks() does not undo fake timers

// Spy on method
const spy = vi.spyOn(object, 'method');
```

## Snapshot Testing

```typescript
test('snapshot test', () => {
  expect(data).toMatchSnapshot();
});

test('inline snapshot', () => {
  expect(result).toMatchInlineSnapshot('5');
});
// Update snapshots: bunx vitest -u
```

## Coverage

```bash
bun add --dev @vitest/coverage-v8
bunx vitest run --coverage
```

Set `coverage.include`: without it the report lists only files that a test
imported, so an untested file does not lower the percentage. Other options:
`provider`, `reporter`, `exclude`, `thresholds`.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick test | `bunx vitest run --reporter=dot --bail=1` |
| CI test | `bunx vitest run --reporter=default --reporter=junit --outputFile.junit=junit.xml` |
| Coverage check | `bunx vitest run --coverage --reporter=dot` |
| Single file | `bunx vitest run src/utils.test.ts --reporter=dot` |
| Failed only | `bunx vitest run --lastFailed --bail=1` |
| Changed code only | `bunx vitest run --changed` |

For detailed examples, advanced patterns, and best practices, see [REFERENCE.md](REFERENCE.md).

## References

- Official docs: https://vitest.dev
- Configuration: https://vitest.dev/config/
- API reference: https://vitest.dev/api/
- Migration from Jest: https://vitest.dev/guide/migration.html
- Coverage: https://vitest.dev/guide/coverage.html
