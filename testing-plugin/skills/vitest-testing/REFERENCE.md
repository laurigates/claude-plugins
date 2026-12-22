# Vitest Testing - Reference

Detailed reference material for Vitest test runner configuration, mocking, migration, and CI/CD integration.

## Recommended Production Configuration

```typescript
// vitest.config.ts
import { configDefaults, defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    globals: true,
    environment: 'node', // or 'happy-dom' for browser-like environment
    setupFiles: ['./test/setup.ts'],
    include: ['**/*.{test,spec}.{js,ts,jsx,tsx}'],
    // Setting exclude replaces the defaults, so spread them
    exclude: [...configDefaults.exclude, 'dist/**', '.next/**'],
    coverage: {
      provider: 'v8', // or 'istanbul'
      reporter: ['text', 'json', 'html', 'lcov'],
      include: ['src/**/*.{ts,tsx}'], // count untested files too
      thresholds: {
        lines: 80,
        functions: 80,
        branches: 80,
        statements: 80,
      },
    },
    testTimeout: 10000,
    restoreMocks: true, // undo vi.spyOn before each test
    unstubGlobals: true, // undo vi.stubGlobal
    unstubEnvs: true, // undo vi.stubEnv
  },
  resolve: {
    alias: {
      '@': new URL('./src', import.meta.url).pathname,
    },
  },
});
```

## Merging with Vite Config

```typescript
// vitest.config.ts
import { defineConfig, mergeConfig } from 'vitest/config';
import viteConfig from './vite.config';

export default mergeConfig(
  viteConfig,
  defineConfig({
    test: {
      globals: true,
      environment: 'happy-dom',
      setupFiles: ['./test/setup.ts'],
      coverage: {
        provider: 'v8',
        reporter: ['text', 'html'],
      },
    },
  })
);
```

## Mocking - Detailed Patterns

### Mock Functions

```typescript
import { vi, test, expect } from 'vitest';

test('mock function', () => {
  const mockFn = vi.fn();

  mockFn('hello');
  mockFn('world');

  expect(mockFn).toHaveBeenCalledTimes(2);
  expect(mockFn).toHaveBeenCalledWith('hello');
  expect(mockFn).toHaveBeenLastCalledWith('world');
});

// Mock implementation
test('mock implementation', () => {
  const mockFn = vi.fn((x: number) => x * 2);

  expect(mockFn(5)).toBe(10);
  expect(mockFn).toHaveBeenCalledWith(5);
});

// Mock return values
test('mock return values', () => {
  const mockFn = vi.fn();

  mockFn.mockReturnValue(42);
  expect(mockFn()).toBe(42);

  mockFn.mockReturnValueOnce(1).mockReturnValueOnce(2);
  expect(mockFn()).toBe(1);
  expect(mockFn()).toBe(2);
  expect(mockFn()).toBe(42); // Returns default
});
```

### Mock Modules

```typescript
import { vi, test, expect } from 'vitest';

// Mock entire module. Hoisted above the imports, so it must be at the top level
vi.mock('./api', () => ({
  fetchUser: vi.fn(() => Promise.resolve({ id: 1, name: 'John' })),
  createUser: vi.fn(),
}));

import { fetchUser } from './api';

test('uses mocked api', async () => {
  const user = await fetchUser(1);
  expect(user).toEqual({ id: 1, name: 'John' });
  expect(fetchUser).toHaveBeenCalledWith(1);
});
```

### Partial Mocking

```typescript
import { vi, test, expect } from 'vitest';

// Mock only specific exports
vi.mock('./utils', async (importOriginal) => {
  const actual = await importOriginal<typeof import('./utils')>();
  return {
    ...actual,
    add: vi.fn(() => 999), // Mock only 'add'
  };
});

import { add, multiply } from './utils';

test('partial mock', () => {
  expect(add(1, 2)).toBe(999); // Mocked
  expect(multiply(2, 3)).toBe(6); // Real implementation
});
```

The mock replaces what *importers* of `./utils` see. A function inside `utils`
that calls `add` itself still calls the real one.

### Mock Timers

```typescript
import { vi, beforeEach, afterEach, test, expect } from 'vitest';

beforeEach(() => {
  vi.useFakeTimers();
});

afterEach(() => {
  vi.useRealTimers(); // vi.restoreAllMocks() leaves the fake timers in place
});

test('timer mocking', () => {
  const callback = vi.fn();

  setTimeout(callback, 1000);
  expect(callback).not.toHaveBeenCalled();

  vi.advanceTimersByTime(1000);
  expect(callback).toHaveBeenCalledTimes(1);
});

test('fast-forward time', () => {
  const callback = vi.fn();

  setInterval(callback, 1000);

  vi.advanceTimersByTime(3500);
  expect(callback).toHaveBeenCalledTimes(3);
});
```

### Mock Globals

```typescript
import { vi, test, expect } from 'vitest';

test('mock fetch', async () => {
  // Undone by unstubGlobals: true, or by vi.unstubAllGlobals()
  vi.stubGlobal('fetch', vi.fn(async () => Response.json({ data: 'mocked' })));

  const response = await fetch('https://api.example.com');
  const data = await response.json();

  expect(data).toEqual({ data: 'mocked' });
  expect(fetch).toHaveBeenCalledWith('https://api.example.com');
});
```

## Coverage - Detailed Configuration

### v8 Provider (Recommended)

```bash
# Install
bun add --dev @vitest/coverage-v8

# Run with coverage
bunx vitest run --coverage
```

**Configuration:**
```typescript
// vitest.config.ts
export default defineConfig({
  test: {
    coverage: {
      provider: 'v8',
      reporter: ['text', 'json', 'html'],
      include: ['src/**/*.ts'],
      exclude: ['src/generated'], // a plain path matches everything inside it
      thresholds: {
        lines: 80,
        functions: 80,
        branches: 80,
        statements: 80,
      },
    },
  },
});
```

### Istanbul Provider

```bash
# Install, then set coverage.provider to 'istanbul'
bun add --dev @vitest/coverage-istanbul
```

Use it where V8 coverage is not available (a runtime other than V8, or browser
mode in Firefox or WebKit). It instruments the source, so it is slower.

## Watch Mode - Detailed

```bash
# Start watch mode (default)
bunx vitest

# Commands in watch mode:
# - a or Enter: rerun all tests
# - r: rerun the current pattern
# - f: rerun only failed tests
# - u: update snapshots
# - i: review failed snapshots one by one
# - p: filter by filename
# - t: filter by test name
# - w: filter by project
# - q: quit
```

Vitest watches only in an interactive terminal; with no TTY or in CI it runs once.
To keep the watcher out of a directory, use Vite's own option:

```typescript
export default defineConfig({
  server: { watch: { ignored: ['**/generated/**'] } },
});
```

## UI Mode

```bash
# Start UI mode
bunx vitest --ui

# Open the printed URL. It carries a token that the UI requires:
# http://localhost:51204/__vitest__/?token=...
```

**Features:**
- Visual test browser
- Click to run specific tests
- View test results and logs
- Filter and search tests
- Inspect coverage

## Setup Files

```typescript
// test/setup.ts
import { afterEach, vi } from 'vitest';

// Runs in every test file, before the file itself
afterEach(() => {
  vi.useRealTimers();
});
```

A `setupFiles` module runs once per test *file*. For something that starts once
per run (a database container), use `globalSetup`.

**Reference in config:**
```typescript
export default defineConfig({
  test: {
    setupFiles: ['./test/setup.ts'],
  },
});
```

## Migration from Jest

### API Compatibility

Most tests need only new imports. What behaves differently:

| Jest | Vitest |
|------|--------|
| `jest.mock('./x', () => value)` with a default export | The factory must return `{ default: value }` |
| `jest.requireActual('./x')` | `await vi.importActual('./x')`, or the factory's `importOriginal` |
| `__mocks__/` for a node module applies by itself | Only after `vi.mock('module')` |
| `mockReset()` leaves an empty function | Restores the original implementation |
| `jest.restoreAllMocks()` | Restores `vi.spyOn` spies only, not `vi.fn()` state |
| Globals always there | Off unless `globals: true` |
| `jest.setTimeout(ms)` | `vi.setConfig({ testTimeout: ms })` |

```typescript
// Works in both Jest and Vitest
import { describe, it, expect, beforeEach, afterEach } from 'vitest';

describe('my tests', () => {
  beforeEach(() => {
    // Setup
  });

  it('should work', () => {
    expect(true).toBe(true);
  });
});
```

### Migration Steps

1. **Replace Jest with Vitest:**
```bash
bun remove jest @types/jest
bun add --dev vitest
```

2. **Update scripts in package.json:**
```json
{
  "scripts": {
    "test": "vitest",
    "test:ci": "vitest run",
    "test:coverage": "vitest run --coverage"
  }
}
```

3. **Convert jest.config.js to vitest.config.ts:**
```typescript
// jest.config.js -> vitest.config.ts
export default defineConfig({
  test: {
    globals: true,
    environment: 'jsdom', // was testEnvironment in Jest
    setupFiles: ['./test/setup.ts'], // was setupFilesAfterEnv in Jest
    coverage: {
      provider: 'v8',
      reporter: ['text', 'html'],
    },
  },
});
```

4. **Update imports:**
```typescript
// Before (Jest)
import { describe, it, expect } from '@jest/globals';

// After (Vitest)
import { describe, it, expect } from 'vitest';
```

5. **Update mocking syntax:**
```typescript
// Jest
jest.mock('./api');
const mockFn = jest.fn();

// Vitest
vi.mock('./api');
const mockFn = vi.fn();
```

## CI/CD Integration

### GitHub Actions

```yaml
name: Test
on:
  push:
    branches: [main]
  pull_request:

jobs:
  test:
    name: Test
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - uses: oven-sh/setup-bun@v2.2.0
        with:
          bun-version: latest

      - name: Install dependencies
        run: bun install --frozen-lockfile

      - name: Run tests
        run: bunx vitest run --coverage

      - name: Upload coverage
        uses: codecov/codecov-action@v4.6.0
        with:
          files: ./coverage/lcov.info
```

### GitLab CI

```yaml
test:
  image: oven/bun:latest
  stage: test
  script:
    - bun install --frozen-lockfile
    - bunx vitest run --coverage --coverage.reporter=text-summary --coverage.reporter=cobertura
  coverage: '/Lines\s*:\s*(\d+(?:\.\d+)?)%/'
  artifacts:
    reports:
      coverage_report:
        coverage_format: cobertura
        path: coverage/cobertura-coverage.xml
```

## Troubleshooting

### Tests Not Running

```bash
# Which test files does the config match?
bunx vitest list --filesOnly

# Use a config from another directory (parents are not searched)
bunx vitest run --config ../vitest.config.ts
```

### ESM Import Errors

Packages in `node_modules` are handed to Node unprocessed. One that ships
TypeScript, extensionless imports or CSS imports then fails to load. Send it
through Vite:

```typescript
// vitest.config.ts
export default defineConfig({
  test: { server: { deps: { inline: ['broken-package'] } } },
});
```

### Coverage Thresholds Failing

```bash
# Show only the files with gaps
bunx vitest run --coverage --coverage.skipFull
```

To raise coverage gradually in an old codebase, set the thresholds to today's
numbers and add `autoUpdate: true`, which raises them whenever coverage improves.

### Slow Tests

```bash
# Test files run in parallel processes (pool: forks). Limit them:
bunx vitest run --maxWorkers=4

# Threads start faster, but native modules may not work in them
bunx vitest run --pool=threads

# Skip the per-file isolation. Only for tests that leave no global state behind
bunx vitest run --no-isolate

# Print the time of each test; over --slowTestThreshold (300 ms) counts as slow
bunx vitest run --reporter=verbose
```

Read the `Duration` line first: a large `import` or `transform` share means
that the modules under test are slow to load, not the tests.
