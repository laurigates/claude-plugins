---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: ast-grep-search
description: Find and replace code patterns structurally with ast-grep. Use when matching code by AST structure, finding functions with specific signatures, or detecting anti-patterns regex cannot match.
user-invocable: false
allowed-tools: Bash(sg *), Bash(ast-grep *), Read, Grep, Glob
effort: low
---

# ast-grep Structural Code Search & Refactoring

Structural code search and refactoring using `ast-grep` — matches code by its AST (abstract syntax tree) rather than text patterns.

## When to Use This Skill

| Use this skill when... | Use something else instead when... |
|------------------------|------------------------------------|
| The pattern depends on AST structure (function shape, call form, argument count) | Searching plain text or regex matches → `tools-plugin:rg-code-search` |
| Refactoring API call sites across many files while preserving captured variables | Running a one-shot anti-pattern scan with a report → `code-antipatterns` |
| Hand-written structural search/replace for an ad-hoc migration | Functional refactors of a known file/directory → `code-refactor` |
| Building a new ast-grep rule for a codebase-specific smell | Looking up agentic flags for an existing linter → `code-lint` |

## When to Use ast-grep vs Grep/ripgrep

| Use ast-grep when... | Use grep/rg when... |
|---------------------|---------------------|
| Pattern depends on code structure | Simple text or regex match |
| Need to match any number of arguments | Searching logs, docs, config |
| Refactoring across many files | One-off literal string search |
| Finding anti-patterns (empty catch, etc.) | Language doesn't matter |
| Replacing while preserving variables | Quick filename/line check |

**Decision rule**: If your search pattern contains wildcards for "any expression," "any arguments," or "any function name," use ast-grep.

## Find References With the Sharpest Instrument

Before changing a symbol, check what else depends on it. The reflex there is
`grep`, which cannot tell a call from a comment, a definition from a mention, or
`foo()` from `"foo"` in a string.

Ladder, sharpest first. Falling back down it is normal; starting at the bottom
for a code symbol is the miss.

| Reach for | When |
|---|---|
| `LSP` — `findReferences`, `incomingCalls`, `goToDefinition` | A language server is running for that filetype. Exact: no comment/string hits, and it follows imports and re-exports that no text pattern can. |
| `ast-grep -p '$FN($$$ARGS)'` | No LSP, or the target is a *shape* rather than a name — a call with a given arity, a decorator, an un-awaited async call. Cross-language, bash included. |
| `rg` | Non-code: markdown, templates, config keys, justfile recipes, workflow YAML. The right tool there, not a fallback. |

Two things that make the middle rung less automatic than it looks. A **bare
identifier pattern matches the definition too** (`ast-grep --lang bash -p 'foo'`
returns `foo() { … }` alongside every call), so an unshaped pattern is just
`grep` with extra syntax. And a language server has to be **on `PATH`**, not
merely installed: one that an editor keeps in its own directory is invisible to
the `LSP` tool, which silently drops that language to the middle rung.

Structural tools carry their own empty-result trap: an `ast-grep` pattern with a
syntax error prints "Pattern contains an ERROR node" on **stderr** and exits 0,
while a valid pattern without matches exits 1. With stderr discarded, the broken
pattern looks like a clean tree. Control-test the negative against a term you know is present, in the tool
you are actually using (`agent-patterns-plugin:tool-result-traps`).

## Pattern Syntax

| Pattern | Matches | Example |
|---------|---------|---------|
| `$VAR` | Single AST node | `console.log($MSG)` |
| `$$$ARGS` | Zero or more nodes | `func($$$ARGS)` |
| `$_` | Single node (no capture) | `$_ == $_` |
| `$A == $A` | Same node repeated | Finds `x == x` (not `x == y`) |

- **Quote patterns in single quotes.** In double quotes the shell expands `$NAME`
  to nothing, `$PATH` to your search path and `$$` to its process id.
- **Name a multi-node capture to reuse it.** `$$$` in `-r` is written into the
  source as the literal text `$$$`: use `f($$$ARGS)` → `g($$$ARGS)`.
- **A statement pattern includes its semicolon.** End the rewrite with `;`.
- A meta-variable stands for a whole node, so `'@old/$REST'` inside a string
  matches nothing.

## Essential Commands

### Search for Patterns

```bash
# Find structural patterns
ast-grep -p 'console.log($$$)' --lang js
ast-grep -p 'def $FUNC($$$): $$$' --lang py
ast-grep -p 'fn $NAME($$$) -> $RET { $$$ }' --lang rs

# Search in specific directory
ast-grep -p 'import $PKG' --lang js src/

# JSON output for parsing
ast-grep -p 'pattern' --lang js --json=compact
```

### Search and Replace

```bash
# Preview changes (default - shows matches)
ast-grep -p 'var $V = $X' -r 'let $V = $X;' --lang js

# Apply changes to all files
ast-grep -p 'var $V = $X' -r 'let $V = $X;' --lang js -U

# Interactive review
ast-grep -p 'oldAPI($$$ARGS)' -r 'newAPI($$$ARGS)' --lang py -i

# Convert function syntax
ast-grep -p 'function($$$ARGS) { return $EXPR }' \
         -r '($$$ARGS) => $EXPR' --lang js -U

```

Changing part of a string, such as an import path prefix, needs a rule with a
`transform`:

```yaml
# import-prefix.yml: ast-grep scan -r import-prefix.yml -U src/
id: import-prefix
language: TypeScript
rule:
  pattern: $PATH
  kind: string_fragment
  regex: ^@old/
  inside: { kind: import_statement, stopBy: end }
transform:
  NEW: { replace: { source: $PATH, replace: '^@old/', by: '@new/' } }
fix: $NEW
```

### Language Codes

| Code | Language | Code | Language |
|------|----------|------|----------|
| `js` | JavaScript | `py` | Python |
| `ts` | TypeScript | `rs` | Rust |
| `jsx` | JSX | `go` | Go |
| `tsx` | TSX | `java` | Java |
| `cpp` | C++ | `rb` | Ruby |
| `c` | C | `php` | PHP |

## Common Patterns by Language

### JavaScript/TypeScript

```bash
# Find React hooks
ast-grep -p 'const [$STATE, $SETTER] = useState($INIT)' --lang jsx

# Find async functions
ast-grep -p 'async function $NAME($$$) { $$$ }' --lang js

# Find type assertions
ast-grep -p '$EXPR as $TYPE' --lang ts

# Find empty catch blocks
ast-grep -p 'try { $$$ } catch ($E) { }' --lang js

# Find eval usage (security)
ast-grep -p 'eval($$$)' --lang js

# Find innerHTML (XSS risk)
ast-grep -p '$ELEM.innerHTML = $$$' --lang js

# Find specific imports
ast-grep -p 'import { $$$IMPORTS } from $PKG' --lang js
```

### Python

```bash
# Find class definitions: with bases, then without
ast-grep -p 'class $NAME($$$BASES): $$$' --lang py
ast-grep -p 'class $NAME: $$$' --lang py

# Find functions with a return annotation ('def $FUNC($$$): $$$' skips them)
ast-grep -p 'def $FUNC($$$) -> $RET: $$$' --lang py

# Find decorators
ast-grep -p '@$DECORATOR' --lang py

# Find dangerous shell calls
ast-grep -p 'os.system($$$)' --lang py

# Find SQL concatenation (injection risk)
ast-grep -p '"SELECT * FROM " + $VAR' --lang py
```

### Rust

```bash
# Find unsafe blocks
ast-grep -p 'unsafe { $$$ }' --lang rs

# Find impl blocks
ast-grep -p 'impl $TRAIT for $TYPE { $$$ }' --lang rs

# Find public functions: without, then with a return type
ast-grep -p 'pub fn $NAME($$$) { $$$ }' --lang rs
ast-grep -p 'pub fn $NAME($$$) -> $RET { $$$ }' --lang rs
```

### Go

```bash
# Find goroutines
ast-grep -p 'go $FUNC($$$)' --lang go

# Find defer statements
ast-grep -p 'defer $FUNC($$$)' --lang go

# Find error handling
ast-grep -p 'if err != nil { $$$ }' --lang go
```

## Common Refactoring Recipes

```bash
# Replace deprecated API calls
ast-grep -p 'oldAPI.$METHOD($$$ARGS)' -r 'newAPI.$METHOD($$$ARGS)' --lang js -U

# Rename a function across files
ast-grep -p 'oldName($$$ARGS)' -r 'newName($$$ARGS)' --lang py -U

# Remove console.log statements (review: `() => console.log(x)` would lose its body)
ast-grep -p 'console.log($$$);' -r '' --lang js -i

# Convert require to import
ast-grep -p 'const $NAME = require($PKG)' \
         -r 'import $NAME from $PKG;' --lang js -i

# Add error handling wrapper
ast-grep -p 'await $EXPR' \
         -r 'await $EXPR.catch(handleError)' --lang ts -i
```

## Command-Line Flags

| Flag | Purpose |
|------|---------|
| `-p, --pattern` | Search pattern |
| `-r, --rewrite` | Replacement pattern |
| `-l, --lang` | Target language |
| `-i, --interactive` | Review changes one by one |
| `-U, --update-all` | Apply all changes |
| `--json` | JSON output (`compact`, `stream`, `pretty`) |
| `-A N` | Lines after match |
| `-B N` | Lines before match |
| `-C N` | Lines around match |
| `--debug-query` | Debug pattern parsing |

## YAML Rules (Scan Mode)

For reusable rules, use `ast-grep scan` with YAML configuration:

```bash
# Scan with config
ast-grep scan -c sgconfig.yml

# Run one rule file, no project needed
ast-grep scan -r rules/no-empty-catch.yml

# Run the project's rules whose id matches a regex
ast-grep scan --filter '^no-empty-catch$'

# Initialize a rules project
ast-grep new project my-linter
ast-grep new rule no-console-log --lang js --yes
```

Minimal rule file:
```yaml
id: no-empty-catch
language: JavaScript
severity: warning
message: Empty catch block hides errors
rule:
  pattern: try { $$$BODY } catch ($E) { }
fix: |-
  try { $$$BODY } catch ($E) { console.error($E) }
```

For comprehensive YAML rule syntax, constraints, transformations, and testing, see [REFERENCE.md](REFERENCE.md).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick structural search | `ast-grep -p 'pattern' --lang js --json=compact` |
| Count matches | `ast-grep -p 'pattern' --lang js --json=stream \| wc -l` |
| File list only | `ast-grep -p 'pattern' --json=stream \| jq -r '.file' \| sort -u` |
| Batch refactor | `ast-grep -p 'old' -r 'new' --lang js -U` |
| Scan with rules | `ast-grep scan --json=stream` |
| Debug pattern | `ast-grep -p 'pattern' --debug-query --lang js` |

## Quick Reference

```bash
# 1. Search for pattern
ast-grep -p 'pattern' --lang js src/

# 2. Preview rewrite
ast-grep -p 'old' -r 'new' --lang js

# 3. Apply rewrite
ast-grep -p 'old' -r 'new' --lang js -U

# 4. Scan with rules
ast-grep scan -c sgconfig.yml

# 5. Debug pattern
ast-grep -p 'pattern' --debug-query --lang js
```
