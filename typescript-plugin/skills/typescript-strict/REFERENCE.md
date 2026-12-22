# TypeScript Strict Mode - Reference

Detailed reference material for TypeScript strict mode configuration.

## Full tsconfig.json Templates

Both are accepted by TypeScript 7.1. The app template without a path alias is in
[SKILL.md](SKILL.md#recommended-tsconfigjson).

### Vite/Bun app with JSX and a path alias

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
    "allowUnreachableCode": false,

    "module": "ESNext",
    "moduleResolution": "Bundler",
    "verbatimModuleSyntax": true,
    "isolatedModules": true,

    "target": "ES2023",
    "lib": ["ES2023", "DOM", "DOM.Iterable"],
    "types": ["vite/client"],
    "jsx": "react-jsx",
    "noEmit": true,
    "skipLibCheck": true,

    "paths": {
      "@/*": ["./src/*"]
    }
  },
  "include": ["src/**/*"]
}
```

Type-check `vite.config.ts` in a second config with `"types": ["node"]`, so
that Node globals stay out of browser code.

### Node.js library (NodeNext)

```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,

    "module": "NodeNext",
    "verbatimModuleSyntax": true,
    "isolatedModules": true,

    "target": "ES2023",
    "lib": ["ES2023"],
    "types": ["node"],

    "rootDir": "./src",
    "outDir": "./dist",
    "declaration": true,
    "declarationMap": true,
    "sourceMap": true,
    "skipLibCheck": true
  },
  "include": ["src/**/*"]
}
```

`types: ["node"]` needs `@types/node` installed. `rootDir` is required once
sources sit in a subdirectory; without it TypeScript 7 stops with TS5011.

## Strict Flags Detailed Examples

### `noImplicitAny`

Disallows variables with implicit `any` type.

```typescript
// Error with noImplicitAny
function add(a, b) {
  //         ^ TS7006: Parameter 'a' implicitly has an 'any' type
  return a + b;
}

// Correct
function add(a: number, b: number): number {
  return a + b;
}
```

### `strictNullChecks`

`null` and `undefined` are distinct from other types.

```typescript
// Error with strictNullChecks
const name: string = null;
//                   ^^^^ Error: Type 'null' is not assignable to type 'string'

// Correct
const name: string | null = null;

// Correct (handle null explicitly)
function greet(name: string | null): string {
  if (name === null) {
    return 'Hello, stranger!';
  }
  return `Hello, ${name}!`;
}
```

### `strictFunctionTypes`

Function parameter types are checked contravariantly.

```typescript
type Logger = (msg: string | number) => void;

// Error with strictFunctionTypes
const log: Logger = (msg: string) => console.log(msg);
//                   ^^^^^^^^^^^^^ Error: Type '(msg: string) => void' is not assignable

// Correct
const log: Logger = (msg: string | number) => console.log(msg);
```

### `strictBindCallApply`

Check that `bind`, `call`, and `apply` are invoked correctly.

```typescript
function greet(name: string, age: number) {
  console.log(`${name} is ${age} years old`);
}

// Error with strictBindCallApply
greet.call(undefined, 'John', '25');
//                            ^^^^ Error: Argument of type 'string' is not assignable to 'number'

// Correct
greet.call(undefined, 'John', 25);
```

### `strictPropertyInitialization`

Class properties must be initialized.

```typescript
class User {
  // Error with strictPropertyInitialization
  name: string;
  //    ^^^^^^ Error: Property 'name' has no initializer

  // Correct (initialize in constructor)
  name: string;
  constructor(name: string) {
    this.name = name;
  }

  // Correct (default value)
  age: number = 0;

  // Correct (definitely assigned assertion)
  id!: number;
}
```

### `noImplicitThis`

Disallow `this` with implicit `any` type.

```typescript
// Error with noImplicitThis
function logName() {
  console.log(this.name);
  //          ^^^^ Error: 'this' implicitly has type 'any'
}

// Correct (explicit this parameter)
function logName(this: { name: string }) {
  console.log(this.name);
}
```

### `noImplicitOverride`

Require `override` keyword for overridden methods.

```typescript
class Base {
  greet() {
    console.log('Hello');
  }
}

class Derived extends Base {
  // Error with noImplicitOverride
  greet() {
    //  ^^^^^ Error: This member must have an 'override' modifier
    console.log('Hi');
  }

  // Correct
  override greet() {
    console.log('Hi');
  }
}
```

### `noPropertyAccessFromIndexSignature`

Force bracket notation for index signatures.

```typescript
type User = {
  name: string;
  [key: string]: string;
};

const user: User = { name: 'John', email: 'john@example.com' };

// Error with noPropertyAccessFromIndexSignature
console.log(user.email);
//              ^^^^^ Error: Property 'email' comes from index signature, use bracket notation

// Correct
console.log(user['email']);

// Also correct (explicit property)
console.log(user.name);
```

### `noFallthroughCasesInSwitch`

Prevent fallthrough in switch statements.

```typescript
function getDiscount(role: string): number {
  switch (role) {
    case 'admin':
      return 0.5;
    // Error with noFallthroughCasesInSwitch
    case 'user':
      //    ^^^^ Error: Fallthrough case in switch
      console.log('User discount');
    case 'guest':
      return 0.1;
  }
}

// Correct
function getDiscount(role: string): number {
  switch (role) {
    case 'admin':
      return 0.5;
    case 'user':
      console.log('User discount');
      return 0.2; // Explicit return
    case 'guest':
      return 0.1;
    default:
      return 0;
  }
}
```

### `exactOptionalPropertyTypes`

Optional properties cannot be set to `undefined` explicitly.

```typescript
type User = {
  name: string;
  age?: number; // Type: number | undefined (implicit)
};

// Error with exactOptionalPropertyTypes
const user: User = { name: 'John', age: undefined };
//                                      ^^^^^^^^^ Error: Type 'undefined' is not assignable

// Correct (omit property)
const user: User = { name: 'John' };

// Correct (assign a value)
const user2: User = { name: 'Jane', age: 25 };
```

## Module Resolution Details

The choice of strategy is in [SKILL.md](SKILL.md#module-resolution).

```typescript
// Bundler
import config from './config.json';
import { add } from './utils';

// NodeNext: the emitted extension, and an import attribute for JSON
import { add } from './utils.js';
import config from './config.json' with { type: 'json' };
```

A package's `exports` lists `types` first, because conditions match in order:

```json
{
  "type": "module",
  "exports": {
    ".": {
      "types": "./dist/index.d.ts",
      "import": "./dist/index.js"
    }
  }
}
```

## Path Mapping

`paths` targets are relative to the `tsconfig.json`. TypeScript 7 removed
`baseUrl` and rejects a target without the leading `./`.

```json
{
  "compilerOptions": {
    "paths": {
      "@/*": ["./src/*"],
      "@components/*": ["./src/components/*"]
    }
  }
}
```

`paths` affects type checking only. The bundler or runtime needs the same
mapping: Bun reads it from `tsconfig.json`, Vite needs an alias.

**Usage:**
```typescript
// Path aliases keep imports clean
import { Button } from '@components/Button';
```

**Vite configuration:**
```typescript
// vite.config.ts
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'vite';

export default defineConfig({
  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url)),
      '@components': fileURLToPath(new URL('./src/components', import.meta.url)),
    },
  },
});
```

## Migrating to Strict Mode

### Step 1: Turn `strict` off explicitly, then add flags

`strict` defaults to true since TypeScript 6, so a gradual migration has to
switch it off first. Leaving it out enables everything at once.

```json
{
  "compilerOptions": {
    "strict": false,
    "noImplicitAny": true,
    "strictFunctionTypes": true,
    "strictBindCallApply": true,
    "noImplicitThis": true
  }
}
```

### Step 2: Fix errors by file

```bash
# Error count per file, worst first
bunx tsc --noEmit --pretty false | grep -oE '^[^(]+' | sort | uniq -c | sort -rn
```

`strictNullChecks` usually produces the most errors. Enable it last, together
with `strictPropertyInitialization`, which needs it.

### Step 3: Replace the individual flags with `strict: true`

```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true
  }
}
```

### Step 4: Optional Strict Flags

```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "noImplicitOverride": true,
    "noPropertyAccessFromIndexSignature": true,
    "exactOptionalPropertyTypes": true
  }
}
```

## Common Patterns

### Handling Null/Undefined

```typescript
// Non-null assertion (use sparingly)
const element = document.getElementById('app')!;

// Optional chaining
const name = user?.profile?.name;

// Nullish coalescing
const displayName = user?.name ?? 'Anonymous';

// Type guard
function isUser(value: unknown): value is User {
  return typeof value === 'object' && value !== null && 'name' in value;
}
```

### Index Signature Safety

```typescript
// Unsafe
const value = obj[key]; // Type: T (wrong)

// Safe with noUncheckedIndexedAccess
const value = obj[key]; // Type: T | undefined

if (value !== undefined) {
  // Type: T
  console.log(value);
}

// Safe with assertion
const value = obj[key];
if (value === undefined) throw new Error('Key not found');
// Type: T (narrowed)
```

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `TS5102` / `TS5108`: option has been removed | A 5.x option. See the table in [SKILL.md](SKILL.md#options-typescript-7-rejects) |
| `TS5112`: tsconfig.json is present but will not be loaded | A file was named on the command line. Run `tsc --noEmit` on the project |
| `Cannot find name 'process'`, `'describe'` | Add the package to `types`; `@types/*` is no longer picked up by itself |
| `TS2307` for a package that is installed | `bunx tsc --noEmit --traceResolution` shows each path tried |
| A tool fails on `ts.createProgram` or another compiler API call | TypeScript 7's main export has only the version number. Keep TypeScript 6 for that tool until it supports 7 |

For an error that cannot be fixed yet, use `@ts-expect-error` with a reason.
Unlike `@ts-ignore` it fails once the error is gone:

```typescript
// @ts-expect-error -- legacy API returns null here
const value: string = legacyCall();
```
