# Testing Configuration Reference

## Report Template

```
Testing Framework Compliance Report
====================================
Project: [name]
Language: [TypeScript | Python | Rust]
Framework: [Vitest 5.x | pytest 9.x | cargo-nextest 0.9.x]

Configuration:
  Config file             <file>                     EXISTS/MISSING
  Test directory          <dir>                      EXISTS/NON-STANDARD
  Coverage provider       <provider>                 CONFIGURED/MISSING
  Environment             <env>                      CONFIGURED/NOT SET
  Coverage include        <patterns>                 CONFIGURED/MISSING

Test Organization:
  Unit tests              <pattern>                  FOUND/NONE
  Integration tests       <dir>                      FOUND/N/A
  E2E tests               <dir>                      FOUND/N/A

Scripts:
  test command            package.json scripts       CONFIGURED/MISSING
  test:watch              package.json scripts       CONFIGURED/MISSING
  test:coverage           package.json scripts       CONFIGURED/MISSING

Overall: [X issues found]

Recommendations:
  - <recommendation>
```

## Vitest Configuration

### Install Dependencies

```bash
npm install --save-dev vitest @vitest/ui @vitest/coverage-v8
# or
bun add --dev vitest @vitest/ui @vitest/coverage-v8
```

The `jsdom` and `happy-dom` environments are separate packages; add the one the config names.

### vitest.config.ts Template

```typescript
import { fileURLToPath } from 'node:url';
import { configDefaults, defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    // Enable globals for compatibility with Jest-style tests
    globals: true,

    // Test environment (jsdom for DOM testing, node for backend)
    environment: 'jsdom', // or 'node', 'happy-dom'

    // Setup files to run before tests
    setupFiles: ['./tests/setup.ts'],

    // Coverage configuration
    coverage: {
      provider: 'v8', // or 'istanbul'
      reporter: ['text', 'json', 'html', 'lcov'],
      // Without `include` only files that a test imports are counted
      include: ['src/**/*.{ts,tsx}'],
      thresholds: {
        lines: 80,
        functions: 80,
        branches: 80,
        statements: 80,
      },
    },

    // Test timeout
    testTimeout: 10000,

    // Include/exclude patterns
    include: ['**/*.{test,spec}.{js,mjs,cjs,ts,mts,cts,jsx,tsx}'],
    // The default excludes only node_modules and .git
    exclude: [...configDefaults.exclude, '**/dist/**', '**/.next/**', '**/out/**'],
  },

  // Resolve aliases (if using path aliases)
  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url)),
    },
  },
});
```

### Package.json Scripts

```json
{
  "scripts": {
    "test": "vitest run",
    "test:watch": "vitest",
    "test:ui": "vitest --ui",
    "test:coverage": "vitest run --coverage",
    "test:ci": "vitest run --coverage --reporter=junit --reporter=default"
  }
}
```

## Jest Configuration

```bash
npm install --save-dev jest ts-jest @types/jest
npm install --save-dev jest-environment-jsdom   # only for testEnvironment: 'jsdom'
```

### jest.config.ts Template

```typescript
import type { Config } from 'jest';

const config: Config = {
  preset: 'ts-jest',
  testEnvironment: 'jsdom',
  roots: ['<rootDir>/src', '<rootDir>/tests'],
  testMatch: ['**/__tests__/**/*.ts', '**/?(*.)+(spec|test).ts'],

  transform: {
    '^.+\\.tsx?$': ['ts-jest', {
      tsconfig: 'tsconfig.json',
    }],
  },

  collectCoverageFrom: [
    'src/**/*.{js,jsx,ts,tsx}',
    '!src/**/*.d.ts',
    '!src/**/*.stories.tsx',
  ],

  // Singular. Jest warns about `coverageThresholds` and enforces nothing
  coverageThreshold: {
    global: {
      lines: 80,
      functions: 80,
      branches: 80,
      statements: 80,
    },
  },

  moduleNameMapper: {
    '^@/(.*)$': '<rootDir>/src/$1',
  },

  setupFilesAfterEnv: ['<rootDir>/tests/setup.ts'],
};

export default config;
```

## Python pytest Configuration

### pyproject.toml Template

```toml
[tool.pytest.ini_options]
testpaths = ["tests"]
python_files = ["test_*.py", "*_test.py"]
python_classes = ["Test*"]
python_functions = ["test_*"]

addopts = [
    "-v",
    "--strict-markers",
    "--strict-config",
    "--cov=src",
    "--cov-report=term-missing",
    "--cov-report=html",
    "--cov-report=xml",
    "--cov-fail-under=80",
]

markers = [
    "unit: Unit tests",
    "integration: Integration tests",
    "e2e: End-to-end tests",
    "slow: Slow running tests",
]

[tool.coverage.run]
source = ["src"]
omit = [
    "*/tests/*",
    "*/migrations/*",
    "*/__init__.py",
]

[tool.coverage.report]
# exclude_lines would replace the defaults, `pragma: no cover` included
exclude_also = [
    "def __repr__",
    "if __name__ == .__main__.:",
    "raise AssertionError",
    "raise NotImplementedError",
    "if 0:",
    "if False:",
    "if TYPE_CHECKING:",
]
```

### Install Dependencies

```bash
uv add --group dev pytest pytest-cov pytest-asyncio pytest-mock
```

## Rust cargo-nextest Configuration

### Install

```bash
cargo install cargo-nextest --locked
```

### .config/nextest.toml Template

```toml
[profile.default]
retries = 0
fail-fast = false

test-threads = "num-cpus"

[profile.ci]
retries = 2
fail-fast = true
test-threads = 2

# Relative to target/nextest/<profile>/, so this is target/nextest/ci/junit.xml
[profile.ci.junit]
path = "junit.xml"
```

### Optional cargo alias (.cargo/config.toml)

```toml
[alias]
nt = "nextest run"
```

An alias named `test` has no effect: Cargo ignores aliases that shadow a built-in
command. Doctests are not run by nextest; run `cargo test --doc` beside it.

## Test Directory Structures

### JavaScript/TypeScript

```
tests/
├── setup.ts              # Test setup and global mocks
├── unit/                 # Unit tests
│   └── utils.test.ts
├── integration/          # Integration tests
│   └── api.test.ts
└── e2e/                  # E2E tests
    └── user-flow.test.ts
```

### Python

```
tests/
├── conftest.py           # pytest fixtures and configuration
├── unit/                 # Unit tests
│   └── test_utils.py
├── integration/          # Integration tests
│   └── test_api.py
└── e2e/                  # E2E tests
    └── test_user_flow.py
```

### Rust

```
tests/
├── integration_test.rs   # Integration tests
└── common/               # Shared test utilities
    └── mod.rs
```

## CI/CD Integration Templates

### JavaScript/TypeScript (Vitest)

```yaml
- name: Run tests
  run: npm test -- --reporter=default --reporter=junit --outputFile.junit=junit.xml --coverage

- name: Upload coverage
  uses: codecov/codecov-action@v7.1.1
  with:
    token: ${{ secrets.CODECOV_TOKEN }}
    files: ./coverage/lcov.info
```

### Python (pytest)

```yaml
- name: Run tests
  run: |
    uv run pytest --junitxml=junit.xml --cov-report=xml

- name: Upload coverage
  uses: codecov/codecov-action@v7.1.1
  with:
    token: ${{ secrets.CODECOV_TOKEN }}
    files: ./coverage.xml
```

### Rust (cargo-nextest)

```yaml
- name: Install nextest
  uses: taiki-e/install-action@nextest

- name: Run tests
  run: cargo nextest run --profile ci --no-fail-fast

- name: Upload test results
  uses: actions/upload-artifact@v7.0.2
  with:
    name: test-results
    path: target/nextest/ci/junit.xml
```

## Migration Guides

### Jest to Vitest

1. **Update dependencies:**
   ```bash
   npm uninstall jest @types/jest
   npm install --save-dev vitest @vitest/ui @vitest/coverage-v8
   ```

2. **Write `vitest.config.ts` and delete `jest.config.*`.** The formats differ, so renaming the file is not enough: `testEnvironment` → `environment`, `setupFilesAfterEnv` → `setupFiles`, `moduleNameMapper` → `resolve.alias`, `coverageThreshold.global` → `coverage.thresholds`, `collectCoverageFrom` → `coverage.include`. `transform` goes away.

3. **Update test imports:**
   ```typescript
   // Before (Jest)
   import { describe, it, expect } from '@jest/globals';

   // After (Vitest)
   import { describe, it, expect, vi } from 'vitest';
   // or globals: true in the config and "types": ["vitest/globals"] in tsconfig.json
   ```

4. **Rename the API:** `jest.fn`/`spyOn`/`mock` → `vi.*`. Behaviour differences (mock hoisting, `mockReset`, module factories) are in `testing-plugin:vitest-testing`.

5. **Update package.json scripts:**
   ```json
   {
     "scripts": {
       "test": "vitest run",
       "test:watch": "vitest"
     }
   }
   ```

### unittest to pytest (Python)

1. **Install pytest:**
   ```bash
   uv add --group dev pytest pytest-cov
   ```

2. **Convert test files:**
   ```python
   # Before (unittest)
   import unittest
   class TestExample(unittest.TestCase):
       def test_something(self):
           self.assertEqual(1, 1)

   # After (pytest)
   def test_something():
       assert 1 == 1
   ```

3. **Convert assertions:**
   - `self.assertEqual(a, b)` -> `assert a == b`
   - `self.assertTrue(x)` -> `assert x`
   - `self.assertRaises(Error)` -> `with pytest.raises(Error):`
