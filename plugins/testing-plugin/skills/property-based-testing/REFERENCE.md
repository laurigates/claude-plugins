# Property-Based Testing - Reference

Detailed reference material for property-based testing with fast-check 5 and
Hypothesis 6. In fast-check 5 every `fc.assert` must be awaited: without `await`
the test passes while the property fails.

## TypeScript/JavaScript (fast-check) - Detailed Reference

### Built-in Generators

```typescript
import * as fc from 'fast-check'

// Numbers
fc.integer()                          // Any integer
fc.integer({ min: 0, max: 100 })      // Range
fc.nat()                              // Natural numbers (>= 0)
fc.float()                            // Floating-point
fc.double()                           // Double precision

// Strings
fc.string()                           // Any string
fc.string({ minLength: 1, maxLength: 10 })
fc.string({ unit: 'binary' })         // Any Unicode, combining and unassigned too
fc.string({ unit: 'binary-ascii' })   // ASCII only
fc.string({ unit: fc.constantFrom(...'0123456789abcdef') }) // Hex strings
fc.emailAddress()                     // Email format

// Arrays and Objects
fc.array(fc.integer())                // Array of integers
fc.array(fc.string(), { minLength: 1, maxLength: 5 })
fc.uniqueArray(fc.integer())          // Array of distinct values
fc.set(fc.integer())                  // Set object
fc.record({                           // Objects
  name: fc.string(),
  age: fc.nat(),
})

// Booleans and Constants
fc.boolean()
fc.constant('value')
fc.constantFrom('a', 'b', 'c')        // Pick from options

// Dates
fc.date()
fc.date({ min: new Date('2020-01-01'), noInvalidDate: true }) // Invalid Date is included by default

// Complex Types
fc.tuple(fc.string(), fc.integer())   // Fixed-size tuple
fc.oneof(fc.string(), fc.integer())   // Union type
fc.option(fc.string())                // string | null
```

### Custom Generators

```typescript
// Generate user objects
const userArbitrary = fc.record({
  id: fc.nat(),
  name: fc.string({ minLength: 1, maxLength: 50 }),
  email: fc.emailAddress(),
  age: fc.integer({ min: 18, max: 120 }),
  roles: fc.array(fc.constantFrom('admin', 'user', 'guest'), {
    minLength: 1,
    maxLength: 3,
  }),
})

test('user validation properties', async () => {
  await fc.assert(
    fc.property(userArbitrary, (user) => {
      const validated = validateUser(user)
      expect(validated.age).toBeGreaterThanOrEqual(18)
      expect(validated.name.length).toBeGreaterThan(0)
      expect(validated.roles.length).toBeGreaterThan(0)
    })
  )
})

// Generate using map
const positiveNumberArbitrary = fc.nat().map((n) => n + 1)

// Generate using chain (dependent values)
const listAndIndexArbitrary = fc
  .array(fc.string(), { minLength: 1 })
  .chain((list) =>
    fc.record({
      list: fc.constant(list),
      index: fc.nat({ max: list.length - 1 }),
    })
  )
```

### Full Property Examples

#### Roundtrip Property (Encode/Decode)

```typescript
test('JSON serialization roundtrip', async () => {
  await fc.assert(
    fc.property(
      fc.record({
        name: fc.string(),
        age: fc.nat(),
        tags: fc.array(fc.string()),
      }),
      (obj) => {
        const serialized = JSON.stringify(obj)
        const deserialized = JSON.parse(serialized)
        expect(deserialized).toEqual(obj)
      }
    )
  )
})
```

#### Idempotence (f(f(x)) = f(x))

```typescript
test('sort is idempotent', async () => {
  await fc.assert(
    fc.property(fc.array(fc.integer()), (arr) => {
      const sorted = sort(arr)
      const doubleSorted = sort(sorted)
      expect(doubleSorted).toEqual(sorted)
    })
  )
})
```

#### Commutativity (f(a, b) = f(b, a))

```typescript
test('addition is commutative', async () => {
  await fc.assert(
    fc.property(fc.integer(), fc.integer(), (a, b) => {
      expect(add(a, b)).toBe(add(b, a))
    })
  )
})
```

#### Associativity ((a + b) + c = a + (b + c))

```typescript
test('addition is associative', async () => {
  await fc.assert(
    fc.property(fc.integer(), fc.integer(), fc.integer(), (a, b, c) => {
      expect(add(add(a, b), c)).toBe(add(a, add(b, c)))
    })
  )
})
```

#### Identity (f(x, identity) = x)

```typescript
test('multiplication identity', async () => {
  await fc.assert(
    fc.property(fc.integer(), (n) => {
      expect(multiply(n, 1)).toBe(n)
    })
  )
})
```

#### Inverse (f(g(x)) = x)

```typescript
test('encryption/decryption inverse', async () => {
  await fc.assert(
    fc.property(fc.string(), fc.string(), (plaintext, key) => {
      const encrypted = encrypt(plaintext, key)
      const decrypted = decrypt(encrypted, key)
      expect(decrypted).toBe(plaintext)
    })
  )
})
```

### Shrinking (Simplifying Failing Cases)

```typescript
// When a property fails, fast-check automatically shrinks
// the input to the minimal failing case

test('finds minimal failing case', async () => {
  await fc.assert(
    fc.property(fc.array(fc.integer()), (arr) => {
      // This will fail for arrays containing 42
      expect(arr).not.toContain(42)
    })
  )
})

// Output:
// Property failed after 1 tests
// Shrunk 5 time(s)
// Counterexample: [[42]]  <- Minimal failing case!
```

### Configuration

```typescript
test('configured property test', async () => {
  await fc.assert(
    fc.property(fc.array(fc.integer()), (arr) => {
      expect(sort(arr)).toEqual(arr.toSorted((a, b) => a - b))
    }),
    {
      numRuns: 1000,      // Run 1000 tests (default: 100)
      seed: 42,           // Same cases every run
      endOnFailure: true, // Do not shrink the failure
      verbose: true,      // Show all generated values
    }
  )
})
```

### Preconditions (Filtering)

```typescript
test('division properties for non-zero divisors', async () => {
  await fc.assert(
    fc.property(fc.integer(), fc.integer(), (a, b) => {
      fc.pre(b !== 0) // Skip cases where b is 0

      const result = divide(a, b)
      expect(multiply(result, b)).toBeCloseTo(a)
    })
  )
})
```

## Python (Hypothesis) - Detailed Reference

### Built-in Strategies

```python
from hypothesis import strategies as st

# Numbers
st.integers()                          # Any integer
st.integers(min_value=0, max_value=100)
st.floats()                            # Floating-point
st.floats(min_value=0.0, max_value=1.0, allow_nan=False)
st.decimals()                          # Decimal precision

# Strings
st.text()                              # Any string
st.text(min_size=1, max_size=10)
st.text(alphabet='abc')                # Limited alphabet
st.binary()                            # Bytes

# Collections
st.lists(st.integers())                # List of integers
st.lists(st.text(), min_size=1, max_size=5)
st.sets(st.integers())                 # Unique values
st.dictionaries(keys=st.text(), values=st.integers())

# Booleans and Constants
st.booleans()
st.just('value')                       # Constant
st.sampled_from(['a', 'b', 'c'])      # Pick from options

# Dates and Times
st.dates()
st.datetimes()
st.times()
st.timedeltas()

# Complex Types
st.tuples(st.text(), st.integers())   # Fixed-size tuple
st.one_of(st.text(), st.integers())   # Union type
```

### Custom Strategies

```python
from hypothesis import strategies as st
from dataclasses import dataclass

@dataclass
class User:
    id: int
    name: str
    email: str
    age: int

# Strategy for generating users
users = st.builds(
    User,
    id=st.integers(min_value=1),
    name=st.text(min_size=1, max_size=50),
    email=st.emails(),
    age=st.integers(min_value=18, max_value=120),
)

@given(users)
def test_user_validation(user):
    validated = validate_user(user)
    assert validated.age >= 18
    assert len(validated.name) > 0
```

```python
# Using map
positive_numbers = st.integers(min_value=0).map(lambda n: n + 1)

# Using composite (dependent values)
@st.composite
def list_and_index(draw):
    items = draw(st.lists(st.text(), min_size=1))
    index = draw(st.integers(min_value=0, max_value=len(items) - 1))
    return items, index
```

### Full Property Examples (Python)

#### Roundtrip Property

```python
import json
from hypothesis import given, strategies as st

@given(st.dictionaries(
    keys=st.text(),
    values=st.one_of(st.integers(), st.text(), st.booleans())
))
def test_json_roundtrip(obj):
    serialized = json.dumps(obj)
    deserialized = json.loads(serialized)
    assert deserialized == obj
```

#### Idempotence

```python
@given(st.lists(st.integers()))
def test_sort_idempotent(arr):
    sorted_once = sorted(arr)
    sorted_twice = sorted(sorted_once)
    assert sorted_once == sorted_twice
```

#### Commutativity

```python
@given(st.integers(), st.integers())
def test_addition_commutative(a, b):
    assert add(a, b) == add(b, a)
```

#### Associativity

```python
@given(st.integers(), st.integers(), st.integers())
def test_addition_associative(a, b, c):
    assert add(add(a, b), c) == add(a, add(b, c))
```

#### Identity

```python
@given(st.integers())
def test_multiplication_identity(n):
    assert multiply(n, 1) == n
```

#### Inverse

```python
@given(st.text(), st.text(min_size=1))
def test_encryption_inverse(plaintext, key):
    encrypted = encrypt(plaintext, key)
    decrypted = decrypt(encrypted, key)
    assert decrypted == plaintext
```

### Shrinking (Python)

```python
from hypothesis import given, strategies as st

@given(st.lists(st.integers()))
def test_finds_minimal_failing_case(arr):
    # This will fail for arrays containing 42
    assert 42 not in arr

# Output:
# Falsifying example: test_finds_minimal_failing_case(
#     arr=[42]  <- Minimal failing case!
# )
```

### Configuration and Settings

```python
from hypothesis import given, settings, strategies as st

@settings(max_examples=1000, deadline=None)
@given(st.lists(st.integers()))
def test_with_custom_settings(arr):
    assert sort(arr) == sorted(arr)

# Global settings
from hypothesis import settings, Verbosity

settings.register_profile("nightly", max_examples=1000, verbosity=Verbosity.verbose)
settings.register_profile("dev", max_examples=100)
settings.load_profile("dev")
```

### Assumptions (Preconditions)

```python
from hypothesis import given, assume, strategies as st

@given(st.integers(), st.integers())
def test_division_properties(a, b):
    assume(b != 0)  # Skip cases where b is 0

    result = divide(a, b)
    assert abs(multiply(result, b) - a) < 0.0001
```

### Stateful Testing

```python
from hypothesis.stateful import RuleBasedStateMachine, rule, invariant
from hypothesis import strategies as st

class ShoppingCartMachine(RuleBasedStateMachine):
    def __init__(self):
        super().__init__()
        self.cart = ShoppingCart()
        self.items = []

    @rule(item=st.text(min_size=1), price=st.floats(min_value=0.01, max_value=1000))
    def add_item(self, item, price):
        self.cart.add(item, price)
        self.items.append((item, price))

    @rule()
    def clear_cart(self):
        self.cart.clear()
        self.items = []

    @invariant()
    def total_matches_items(self):
        expected_total = sum(price for _, price in self.items)
        assert abs(self.cart.total() - expected_total) < 0.01

# Run stateful test
TestCart = ShoppingCartMachine.TestCase
```

## Python (Hypothesis) - Advanced Reference

### Recursive Data Structures

```python
from hypothesis import given
import hypothesis.strategies as st

# Recursive JSON-like structure
json_values = st.recursive(
    base=st.one_of(
        st.none(),
        st.booleans(),
        st.integers(),
        st.floats(allow_nan=False),
        st.text()
    ),
    extend=lambda children: st.one_of(
        st.lists(children),
        st.dictionaries(st.text(), children)
    ),
    max_leaves=50
)

@given(json_values)
def test_json_serialization(value):
    assert json.loads(json.dumps(value)) == value
```

### Filtered and Mapped Strategies

```python
# filter: Remove unwanted values
positive_ints = st.integers().filter(lambda x: x > 0)
non_empty_text = st.text().filter(lambda s: len(s.strip()) > 0)

# map: Transform generated values
upper_text = st.text().map(str.upper)
abs_ints = st.integers().map(abs)

# fixed_dictionaries: different strategy per key
st.fixed_dictionaries({
    "name": st.text(min_size=1),
    "age": st.integers(min_value=0, max_value=120),
    "scores": st.lists(st.floats(min_value=0, max_value=100))
})
```

### Type Annotation Strategies

```python
from hypothesis.strategies import from_type, register_type_strategy
from dataclasses import dataclass

@dataclass
class Config:
    name: str
    port: int
    debug: bool

@given(from_type(Config))
def test_config(config: Config):
    assert isinstance(config.name, str)
    assert isinstance(config.port, int)

# Register custom strategy for a type
register_type_strategy(MyCustomType, st.builds(
    MyCustomType,
    value=st.integers()
))

# From regex patterns
st.from_regex(r"[a-z]+@[a-z]+\.[a-z]{2,3}", fullmatch=True)
```

### Stateful Testing with Preconditions

```python
from hypothesis.stateful import RuleBasedStateMachine, rule, precondition, invariant
import hypothesis.strategies as st

class DatabaseStateMachine(RuleBasedStateMachine):
    """Test database operations as a state machine."""

    def __init__(self):
        super().__init__()
        self.db = Database()
        self.model = {}  # Simple dict as oracle

    @rule(key=st.text(min_size=1), value=st.integers())
    def put(self, key, value):
        self.db.put(key, value)
        self.model[key] = value

    # sampled_from needs a real sequence, and the model is known only at run
    # time, so draw from it inside the rule
    @precondition(lambda self: len(self.model) > 0)
    @rule(data=st.data())
    def get(self, data):
        key = data.draw(st.sampled_from(sorted(self.model)))
        assert self.db.get(key) == self.model[key]

    @precondition(lambda self: len(self.model) > 0)
    @rule(data=st.data())
    def delete(self, data):
        key = data.draw(st.sampled_from(sorted(self.model)))
        self.db.delete(key)
        del self.model[key]

    @invariant()
    def size_matches(self):
        assert self.db.size() == len(self.model)

TestDatabase = DatabaseStateMachine.TestCase
```

### Bundle-Based State Machines

```python
from hypothesis.stateful import Bundle, RuleBasedStateMachine, rule

class FileSystemMachine(RuleBasedStateMachine):
    files = Bundle("files")
    directories = Bundle("directories")

    def __init__(self):
        super().__init__()
        self.fs = FakeFileSystem()

    @rule(target=directories, name=st.text(min_size=1, max_size=10))
    def create_directory(self, name):
        self.fs.mkdir(name)
        return name

    @rule(target=files, directory=directories, name=st.text(min_size=1))
    def create_file(self, directory, name):
        path = f"{directory}/{name}"
        self.fs.touch(path)
        return path

    @rule(path=files)
    def read_file(self, path):
        assert self.fs.exists(path)
```

### Advanced Settings

```python
from hypothesis import given, settings, HealthCheck, Phase, Verbosity

@settings(
    max_examples=1000,
    deadline=5000,               # 5 second deadline per example
    suppress_health_check=[
        HealthCheck.too_slow,
        HealthCheck.data_too_large,
        HealthCheck.filter_too_much,
    ],
    phases=[
        Phase.explicit,          # Run @example cases
        Phase.reuse,             # Replay from database
        Phase.generate,          # Generate new examples
        Phase.target,            # Follow target() towards larger values
        Phase.shrink,            # Minimize failures
        Phase.explain,           # Say which parts of the input matter
    ],
    verbosity=Verbosity.verbose,
    derandomize=True,            # Deterministic for CI
    database=None,               # Disable example database
)
@given(st.integers())
def test_with_custom_settings(x):
    assert process(x) is not None
```

### Profile Management (with environment variable)

```python
# conftest.py
from hypothesis import settings, Verbosity
import os

settings.register_profile("dev", max_examples=50, deadline=1000)
# "ci" replaces the built-in profile; inherit from it to keep derandomize=True
settings.register_profile("ci", settings.get_profile("ci"), max_examples=500)
settings.register_profile("debug", max_examples=10, deadline=None,
                          verbosity=Verbosity.debug)

# Your own variable: Hypothesis does not read one
settings.load_profile(os.getenv("HYPOTHESIS_PROFILE", "ci" if os.getenv("CI") else "dev"))
```

### Debugging Failing Tests

```python
# Verbose mode with debug output
@given(st.lists(st.integers()))
@settings(
    verbosity=Verbosity.debug,
    max_examples=10,
    phases=[Phase.generate],  # Skip shrinking for speed
    print_blob=True           # Print input data blob
)
def test_debug(items):
    result = buggy_function(items)
    assert result is not None

# Add debug info visible on failure
from hypothesis import note

@given(st.dictionaries(st.text(), st.integers()))
def test_with_notes(data):
    note(f"Input size: {len(data)}")
    note(f"Keys: {list(data.keys())[:5]}")
    result = transform(data)
    assert validate(result)

# Reproduce specific failure from output
@given(st.lists(st.integers()))
@example([1, 2, -2147483648])  # Failing case from Hypothesis output
def test_reproduce_failure(items):
    result = process(items)
    assert result is not None

# Reset the Hypothesis example database
# rm -rf .hypothesis/
# Or disable per-test: @settings(database=None)
```

### Common Property Patterns (Python)

```python
# Testing collection invariants
@given(st.lists(st.integers()))
def test_list_properties(items):
    sorted_items = sorted(items)
    assert sorted(sorted_items) == sorted_items  # Idempotent
    assert len(sorted_items) == len(items)        # Preserves length
    assert set(sorted_items) == set(items)        # Preserves elements

# Testing string invariants
@given(st.text(), st.text())
def test_string_operations(s1, s2):
    assert (s1 + s2).startswith(s1)
    assert (s1 + s2).endswith(s2)
    assert len(s1 + s2) == len(s1) + len(s2)
    assert s1.strip() == s1.strip().strip()  # strip is idempotent

# Testing numeric properties
@given(st.floats(allow_nan=False, allow_infinity=False,
                 min_value=-1e10, max_value=1e10))
def test_numeric_stability(x):
    assert float(str(x)) == pytest.approx(x)
```

## Real-World Examples

### TypeScript: URL Parser

```typescript
import * as fc from 'fast-check'

test('URL parsing roundtrip', async () => {
  await fc.assert(
    fc.property(
      fc.webUrl(), // Built-in URL generator
      (url) => {
        const parsed = parseURL(url)
        const reconstructed = buildURL(parsed)
        expect(normalizeURL(reconstructed)).toBe(normalizeURL(url))
      }
    )
  )
})
```

### Python: Data Validation

```python
from hypothesis import given, strategies as st
from pydantic import BaseModel, ValidationError

class Product(BaseModel):
    name: str
    price: float
    quantity: int

@given(st.builds(
    Product,
    name=st.text(min_size=1),
    price=st.floats(min_value=0.01, max_value=10000),
    quantity=st.integers(min_value=0, max_value=1000),
))
def test_product_validation_accepts_valid_data(product):
    # Should not raise
    validated = Product(**product.model_dump())
    assert validated.price > 0
    assert validated.quantity >= 0
```

### TypeScript: List Operations

```typescript
test('filter and map compose correctly', async () => {
  await fc.assert(
    fc.property(
      fc.array(fc.integer()),
      fc.func(fc.boolean()),
      fc.func(fc.integer()),
      (arr, predicate, transform) => {
        // Pass one argument on purpose: a generated function hashes *all* its
        // arguments, and filter/map also hand over the index and the array
        const twoPasses = arr.filter((x) => predicate(x)).map((x) => transform(x))
        const onePass = arr.flatMap((x) => (predicate(x) ? [transform(x)] : []))
        expect(twoPasses).toEqual(onePass)
      }
    )
  )
})
```

### Python: Cache Behavior

```python
from hypothesis import given, strategies as st

@given(st.text(), st.integers())
def test_cache_returns_same_value(key, value):
    cache = Cache()

    # First set
    cache.set(key, value)
    result1 = cache.get(key)

    # Second get should return same value
    result2 = cache.get(key)

    assert result1 == value
    assert result2 == value
```

## Best Practices

**Start with Properties**
- Identify mathematical properties (commutative, associative)
- Look for roundtrip properties (encode/decode)
- Test invariants (things that should always be true)
- Verify contracts and postconditions

**Complement Example-Based Tests**
```typescript
// Use both approaches
test('addition examples', () => {
  expect(add(2, 3)).toBe(5)
  expect(add(-1, 1)).toBe(0)
})

test('addition properties', async () => {
  await fc.assert(
    fc.property(fc.integer(), fc.integer(), (a, b) => {
      expect(add(a, b)).toBe(add(b, a)) // Commutative
      expect(add(a, 0)).toBe(a)          // Identity
    })
  )
})
```

**Shrinking is Your Friend**
- Don't ignore shrunk counterexamples
- Minimal failing cases reveal root causes
- Shrinking finds edge cases you'd never write by hand

**Performance Considerations**
```typescript
// Limit expensive tests
await fc.assert(
  fc.property(fc.array(fc.integer()), (arr) => {
    expensiveOperation(arr)
  }),
  { numRuns: 50 } // Reduce from default 100
)
```

**Reproducibility**
```python
# Set seed for reproducible failures
@settings(derandomize=True)
@given(st.lists(st.integers()))
def test_reproducible(arr):
    assert process(arr) is not None
```

## Common Pitfalls

**Overly Permissive Assertions**
```typescript
// BAD: Too weak
await fc.assert(
  fc.property(fc.array(fc.integer()), (arr) => {
    expect(sort(arr)).toBeDefined() // Passes even if sort is broken!
  })
)

// GOOD: Specific properties
await fc.assert(
  fc.property(fc.array(fc.integer()), (arr) => {
    const sorted = sort(arr)
    // Check actual properties
    for (let i = 1; i < sorted.length; i++) {
      expect(sorted[i]).toBeGreaterThanOrEqual(sorted[i - 1])
    }
  })
)
```

**Too Many Assumptions**
```python
# BAD: Filters out too many cases
@given(st.integers(), st.integers())
def test_slow(a, b):
    assume(a > 100)
    assume(a < 110)
    assume(b > 200)
    assume(b < 210)
    # Better to use specific strategy!

# GOOD: Generate what you need
@given(st.integers(min_value=101, max_value=109),
       st.integers(min_value=201, max_value=209))
def test_fast(a, b):
    # No filtering needed
```

**Testing Implementation, Not Properties**
```typescript
// BAD: Tests implementation
await fc.assert(
  fc.property(fc.array(fc.integer()), (arr) => {
    const spy = vi.spyOn(Math, 'max')
    sort(arr)
    expect(spy).toHaveBeenCalled() // Testing how it's implemented
  })
)

// GOOD: Tests properties
await fc.assert(
  fc.property(fc.array(fc.integer()), (arr) => {
    const sorted = sort(arr)
    // Test what it does, not how
    expect(sorted.length).toBe(arr.length)
    expect(new Set(sorted)).toEqual(new Set(arr))
  })
)
```

## CI/CD Integration

### TypeScript

```json
{
  "scripts": {
    "test": "vitest",
    "test:property": "vitest run -t 'property'",
    "test:ci": "vitest run --coverage"
  }
}
```

### Python

```yaml
# .github/workflows/test.yml
name: Tests

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0
      - uses: astral-sh/setup-uv@v1.0.7
      - run: uv sync
      - run: uv run pytest --hypothesis-show-statistics
```

## Troubleshooting

**Tests taking too long**
```typescript
// Reduce number of runs
await fc.assert(property, { numRuns: 50 })
```

```python
@settings(max_examples=50)
@given(...)
```

**Hard to find failing case**
```typescript
// Increase attempts
await fc.assert(property, { numRuns: 10000 })
```

**Flaky property tests**
```python
# Replay the exact failure that Hypothesis printed, then remove the line
@reproduce_failure('6.177.2', b'...')

# Same examples on every run: hides the flake, does not fix it
@settings(derandomize=True)
```

**Too many filtered cases**
```
Hypothesis: Unable to satisfy assumptions
```
Use more specific generators instead of `assume()`.
