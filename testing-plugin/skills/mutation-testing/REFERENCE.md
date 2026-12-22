# Mutation Testing - Reference

Detailed reference material for mutation testing with Stryker and mutmut.

## Stryker Configuration

```typescript
// stryker.config.mjs
/** @type {import('@stryker-mutator/api/core').PartialStrykerOptions} */
export default {
  reporters: ['html', 'json', 'clear-text', 'progress'],
  testRunner: 'vitest',

  // Files to mutate
  mutate: [
    'src/**/*.ts',
    '!src/**/*.test.ts',
    '!src/**/*.spec.ts',
    '!src/**/*.d.ts',
  ],

  // Thresholds for CI
  thresholds: {
    high: 80,
    low: 60,
    break: 60, // Fail build if below this
  },

  // Reuse the results of unchanged mutants and tests. Keep the file out of
  // .stryker-tmp: Stryker deletes that directory after a successful run
  incremental: true,
  incrementalFile: 'reports/stryker-incremental.json', // the default

  // Default: CPU count - 1
  concurrency: 4,

  // Added to the measured time of the tests (default 5000)
  timeoutMS: 5000,
}
```

Coverage analysis is `perTest` by default: each mutant runs only the tests that
cover it. Add `.stryker-tmp/` and `reports/` to `.gitignore`.

## Common Mutation Types (TypeScript/JavaScript)

```typescript
// Arithmetic Operator
// Original: a + b
// Mutant: a - b   (* becomes /, % becomes *)

// Equality Operator
// Original: a > b
// Mutants: a >= b, a <= b   (=== becomes !==)

// Conditional Expression
// Original: if (a > b)
// Mutants: if (true), if (false)

// Logical Operator
// Original: a && b
// Mutant: a || b   (?? becomes &&)

// Boolean Literal
// Original: !condition
// Mutant: condition

// Unary Operator
// Original: -a
// Mutant: +a

// Block Statement
// Original: { save(order) }
// Mutant: {}

// String Literal
// Original: 'hello'
// Mutant: ''   (an empty string becomes 'Stryker was here!')

// Boolean Literal
// Original: true
// Mutants: false

// Array Declaration
// Original: [1, 2, 3]
// Mutants: []
```

## Common Mutation Types (Python)

```python
# Arithmetic and assignment operators
# a + b -> a - b;  a += 1 -> a = 1, a -= 1

# Comparison operators
# a > b -> a >= b

# Logical operators
# a and b -> a or b;  not a -> a

# Literals
# True -> False;  42 -> 43;  "hello" -> "XXhelloXX", "HELLO"

# Assignments and calls
# x = f(a, b) -> x = None, f(None, b), f(a, )
```

## Ignoring Specific Mutations

### Stryker

```typescript
// Disable mutation for a block
// Stryker disable all
function debugOnlyCode() {
  console.log('This won\'t be mutated')
}
// Stryker restore all

// Disable specific mutator
// Stryker disable next-line ArithmeticOperator
const total = price + tax
```

### mutmut

```python
# Exclude an entire function: `block`, on the def line. A plain
# `no mutate` there, or on the line above, does not cover the body
def legacy_code():  # pragma: no mutate block
    return 1

# Exclude specific line
result = expensive_computation()  # pragma: no mutate
```

## mutmut Configuration

```toml
# pyproject.toml
[tool.mutmut]
source_paths = ["src/"]
only_mutate = ["src/shop/*"]           # optional, default: all of source_paths
do_not_mutate = ["src/shop/_vendor/*"]
pytest_add_cli_args_test_selection = ["tests/unit"]
mutate_only_covered_lines = true
also_copy = ["fixtures/"]              # other files the tests read
```

The tests run on a copy in `mutants/`, so a test that reads a file outside
`tests/` fails there until the path is in `also_copy`. Add `mutants/` to
`.gitignore`. The 2.x keys `runner` and `backup` are ignored; `paths_to_mutate`
and `tests_dir` still work with a deprecation warning.

## mutmut Filtering Results

```bash
# Show only survived mutants
uv run mutmut results | grep ': survived'

# Include killed mutants (hidden by default)
uv run mutmut results --all true | grep ': killed'

# Mutants of one module
uv run mutmut results | grep ' shop\.calc\.'
```

## CI/CD Integration

### Stryker (GitHub Actions)

```yaml
# .github/workflows/mutation.yml
name: Mutation Testing

on:
  pull_request:
    branches: [main]

jobs:
  mutation:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - name: Setup Bun
        uses: oven-sh/setup-bun@v1.2.2

      - name: Install dependencies
        run: bun install

      - name: Run mutation tests
        run: bun run stryker run

      - name: Upload mutation report
        uses: actions/upload-artifact@v3.2.2
        if: always()
        with:
          name: mutation-report
          path: reports/mutation/mutation.html
```

### mutmut (GitHub Actions)

```yaml
# .github/workflows/mutation.yml
name: Mutation Testing

on:
  pull_request:
    branches: [main]

jobs:
  mutation:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - name: Install uv
        uses: astral-sh/setup-uv@v1.0.7

      - name: Install dependencies
        run: uv sync

      - name: Run mutation tests
        run: uv run mutmut run

      - name: Show results
        if: always()
        run: uv run mutmut results

      - name: Fail below 80%
        run: |
          uv run mutmut export-cicd-stats
          jq -e '.killed / .total >= 0.8' mutants/mutmut-cicd-stats.json
```

`mutmut run` exits 0 when mutants survive, so the job needs its own threshold.

## Survived Mutants Analysis

**Common Reasons Mutants Survive:**

### 1. Missing assertions

```typescript
// Mutant survives
test('processes data', () => {
  processData(input)
  // No assertion!
})

// Fix: Add assertion
test('processes data', () => {
  const result = processData(input)
  expect(result).toEqual(expected)
})
```

### 2. Weak assertions

```python
# Mutant survives
def test_calculation():
    result = calculate(10, 5)
    assert result > 0  # Too weak!

# Fix: Specific assertion
def test_calculation():
    result = calculate(10, 5)
    assert result == 15
```

### 3. Dead code

```typescript
function size(x: number) {
  if (x > 10) return 'large'
  if (x > 20) return 'huge' // never reached: every x > 20 returned above
  return 'small'
}

// Mutants of the second line survive every test. Fix the order, or remove it
```

### 4. Equivalent mutants

```typescript
// Original
const result = x + 0

// Mutant (mathematically equivalent)
const result = x - 0

// Both produce same result - valid survivor
```

## Best Practices

**When to Run Mutation Tests**
- After achieving high code coverage (80%+)
- Before major releases
- On critical business logic modules
- When test quality is questioned
- In CI for important branches

**Incremental Approach**
1. Start with core business logic modules
2. Fix survived mutants
3. Gradually expand coverage
4. Integrate into CI pipeline
5. Maintain high mutation score

**Performance Optimization**
```typescript
// Stryker
export default {
  // Reuse earlier results
  incremental: true,

  // Focus on important files
  mutate: ['src/core/**/*.ts', 'src/utils/**/*.ts'],

  // Skip mutants that need every test to run again
  ignoreStatic: true,

  // Drop mutants that do not compile (@stryker-mutator/typescript-checker)
  checkers: ['typescript'],
  tsconfigFile: 'tsconfig.json',
}
```

mutmut keeps its results in `mutants/` and re-runs only what changed. Cache that
directory between CI runs, and name the mutants to run fewer of them.

**Common Pitfalls**
- Running mutation tests before basic coverage
- Expecting 100% mutation score
- Not excluding generated code
- Treating equivalent mutants as failures
- Running full mutation suite on every commit

**Integration with Coverage**
```bash
# 1. First, ensure good coverage
bunx vitest run --coverage
# Target: 80%+ coverage

# 2. Then, validate test quality with mutations
npx stryker run
# Target: 80%+ mutation score
```

## Workflow Examples

### TypeScript/Vitest/Stryker

```bash
# 1. Write tests with coverage
bunx vitest run --coverage

# 2. Check coverage report
open coverage/index.html
# Ensure 80%+ coverage

# 3. Run mutation testing
npx stryker run

# 4. Check mutation report
open reports/mutation/mutation.html

# 5. Fix survived mutants by improving tests
# (Review each survived mutant)

# 6. Re-run mutation tests
npx stryker run --incremental
```

### Python/pytest/mutmut

```bash
# 1. Write tests with coverage
uv run pytest --cov

# 2. Check coverage report
uv run pytest --cov --cov-report=html
open htmlcov/index.html
# Ensure 80%+ coverage

# 3. Run mutation testing
uv run mutmut run

# 4. Check results
uv run mutmut results

# 5. Investigate survived mutants
uv run mutmut show <mutant-name>

# 6. Fix weak tests

# 7. Re-run the mutants of the fixed module
uv run mutmut run "mypkg.fixed_module.*"
```

## Improving Weak Tests

### Pattern: Insufficient Assertions

```typescript
// Before: Mutation survives
test('calculates sum', () => {
  const result = sum([1, 2, 3])
  expect(result).toBeGreaterThan(0) // Weak!
})

// After: Mutation killed
test('calculates sum correctly', () => {
  expect(sum([1, 2, 3])).toBe(6)
  expect(sum([0, 0, 0])).toBe(0)
  expect(sum([-1, 1])).toBe(0)
  expect(sum([])).toBe(0)
})
```

### Pattern: Missing Edge Cases

```python
# Before: Mutation survives
def test_divide():
    result = divide(10, 2)
    assert result == 5

# After: Mutation killed
def test_divide():
    assert divide(10, 2) == 5
    assert divide(9, 3) == 3
    assert divide(7, 2) == 3.5
    with pytest.raises(ZeroDivisionError):
        divide(10, 0)
```

### Pattern: Boundary Conditions

```typescript
// Before: Mutation survives
test('validates age', () => {
  expect(isValidAge(25)).toBe(true)
})

// After: Mutation killed (tests boundaries)
test('validates age boundaries', () => {
  expect(isValidAge(18)).toBe(true)   // Min valid
  expect(isValidAge(17)).toBe(false)  // Just below
  expect(isValidAge(100)).toBe(true)  // Max valid
  expect(isValidAge(101)).toBe(false) // Just above
  expect(isValidAge(0)).toBe(false)
  expect(isValidAge(-1)).toBe(false)
})
```

## Troubleshooting

**Mutation tests taking too long**
```typescript
// Stryker: the default concurrency already uses all CPUs but one.
// Mutate less, reuse results, skip static mutants
export default {
  mutate: ['src/core/**/*.ts'],
  incremental: true,
  ignoreStatic: true,
}
```

```bash
# mutmut: how long will each mutant take, and which tests are slow?
uv run mutmut print-time-estimates | head -20
```

**Too many survived mutants**
- Focus on critical modules first
- Add specific assertions
- Test boundary conditions
- Review mutation details

**All tests failing**
```bash
# Verify tests pass before mutations
bunx vitest run  # or uv run pytest
```

**False positives (equivalent mutants)**
```typescript
// Ignore mathematically equivalent mutants
// Stryker disable next-line ArithmeticOperator: x + 0 and x - 0 are equal
const result = x + 0
```
