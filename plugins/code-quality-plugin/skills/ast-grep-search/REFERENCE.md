# ast-grep YAML Rule Reference

Reference for writing ast-grep YAML rules for custom linting, refactoring, and code analysis. The rules were run with ast-grep 0.51.

The rule fragments in this file show one `rule:` per `---` document. A real rule also needs `id` and `language`.

## Rule File Structure

```yaml
id: no-old-client            # Required: unique rule ID
language: JavaScript         # Required: target language
severity: error              # error | warning | info | hint | off
message: Use NewClient instead of $OLD   # One line, may use meta-variables
note: |                      # Longer explanation, Markdown
  OldClient is removed in the next major version.
url: https://docs.example.com  # Link to documentation

rule:                        # Required: matching rule
  pattern: new $OLD($$$ARGS)

constraints:                 # Filter single meta-variables ($X, not $$$X)
  OLD:
    regex: ^Old

transform:                   # Derive new variables from captures
  NEW:
    replace:
      source: $OLD
      replace: '^Old'
      by: 'New'

fix: new $NEW($$$ARGS)       # Auto-fix template

labels:                      # Highlight captured meta-variables
  OLD:
    style: primary           # primary | secondary
    message: this class

files:                       # Only these paths
  - 'src/**/*.js'
ignores:                     # Never these paths
  - '**/vendor/**'
```

**A multi-node capture needs a name to be reused.** `$$$` in `pattern` matches,
but `$$$` in `fix` or `-r` is written into the source as the literal text
`$$$`. Name it on both sides: `$$$ARGS`.

**A pattern for a statement also matches its semicolon.** End the `fix` with
`;`, or it is dropped.

## Rule Types

### Atomic Rules

```yaml
# Pattern matching - matches code structure
rule:
  pattern: console.log($$$)
---
# Kind matching - matches AST node type
rule:
  kind: function_declaration
  has:
    field: name
    regex: '^test_'
---
# Regex matching - matches node text; pair it with kind
rule:
  kind: comment
  regex: 'TODO|FIXME|XXX'
```

### Relational Rules

By default a relational rule looks at the **direct** neighbour only (`stopBy:
neighbor`). To search all descendants or ancestors, add `stopBy: end`; without
it most `has` / `inside` rules match nothing and report no error.

```yaml
# has: contains a descendant
rule:
  pattern: Promise.all($ARGS)
  has:
    pattern: await $_
    stopBy: end
---
# inside: appears within an ancestor
rule:
  pattern: await $_
  inside:
    kind: for_statement
    stopBy: end
---
# follows: comes after a sibling
rule:
  pattern: $A();
  follows:
    pattern: $B = $C;
    stopBy: end
---
# precedes: comes before a sibling
rule:
  kind: lexical_declaration
  precedes:
    kind: return_statement
```

### Composite Rules

```yaml
# all: AND logic
rule:
  all:
    - pattern: async function $NAME($$$) { $$$ }
    - not:
        has:
          pattern: await $_
          stopBy: end
---
# any: OR logic
rule:
  any:
    - pattern: var $VAR = $INIT
    - pattern: let $VAR = $INIT
---
# not: negation
rule:
  pattern: function $NAME($$$) { $$$ }
  not:
    has:
      kind: return_statement
      stopBy: end
```

### Utility Rules

Reusable rules, local to the file under `utils`, or shared through `utilDirs`:

```yaml
utils:
  is-console-call:
    kind: call_expression
    has:
      field: function
      pattern: console.$METHOD

rule:
  matches: is-console-call
```

## Constraints

One entry per meta-variable. Combine conditions with `any` / `all`:

```yaml
rule:
  pattern: if ($COND) { $$$ }

constraints:
  COND:
    any:
      - regex: '^(true|false)$'    # Text constraint
      - kind: assignment_expression # Type constraint
      - pattern: $A == $B          # Structure constraint
```

## Transformations

```yaml
rule:
  pattern: const $NAME = $TEXT

transform:
  # Regex replacement
  RENAMED:
    replace:
      source: $NAME
      replace: 'Test$'
      by: 'Spec'

  # Substring extraction (drops the quotes of a string)
  TRIMMED:
    substring:
      source: $TEXT
      startChar: 1
      endChar: -1

  # Case conversion: upperCase | lowerCase | capitalize | camelCase |
  # snakeCase | kebabCase | pascalCase
  UPPER:
    convert:
      source: $NAME
      toCase: upperCase

fix: const $RENAMED = `$TRIMMED` // $UPPER
```

## File Globbing

`files` and `ignores` take globs relative to the directory of `sgconfig.yml`,
without a leading `./`. `ignores` is checked first.

```yaml
files:
  - 'src/**/*.ts'
  - 'src/**/*.tsx'

ignores:
  - '**/*.test.ts'
  - '**/dist/**'
```

## Multiple Rules in One File

Separate with `---`:

```yaml
id: no-var
language: JavaScript
severity: error
message: Use let or const instead of var
rule:
  pattern: var $VAR = $INIT
fix: let $VAR = $INIT;

---
id: no-console
language: JavaScript
severity: warning
message: Remove console statements
rule:
  pattern: console.$METHOD($$$)
```

## Example Rules

### Security: No eval

```yaml
id: no-eval
language: JavaScript
severity: error
message: Never run a string as code
rule:
  any:
    - pattern: eval($$$)
    - pattern: new Function($$$)
    - all:
        - any:
            - pattern: setTimeout($CODE, $$$)
            - pattern: setInterval($CODE, $$$)
        - has:
            kind: arguments
            has:
              kind: string
              nthChild: 1
```

### Quality: No nested ternary

```yaml
id: no-nested-ternary
language: JavaScript
severity: warning
message: Avoid nested ternary expressions
rule:
  kind: ternary_expression
  has:
    kind: ternary_expression
    stopBy: end
```

### Refactoring: Modernize var

```yaml
id: modernize-constant
language: JavaScript
severity: info
message: Use const for constants
rule:
  pattern: var $VAR = $INIT
constraints:
  VAR:
    regex: '^[A-Z_]+$'
fix: const $VAR = $INIT;
```

### Performance: No array in loop

```yaml
id: no-array-in-loop
language: JavaScript
severity: warning
message: Avoid creating arrays inside loops
rule:
  kind: array
  inside:
    any:
      - kind: for_statement
      - kind: for_in_statement
      - kind: while_statement
      - kind: do_statement
    stopBy: end
```

## Testing Rules

### Test file structure

One file per rule in the `testDir`; `id` is the id of the rule under test:

```yaml
# rule-tests/no-console-test.yml
id: no-console
valid:
  - logger.error('error')
  - const log = console.log
invalid:
  - console.log('test')
  - console.log(x, y)
```

### Test commands

```bash
ast-grep test --skip-snapshot-tests   # Check valid/invalid only
ast-grep test --update-all            # Write the snapshots
ast-grep test                         # Also compare with the snapshots
ast-grep test -c sgconfig.yml         # With specific config
```

Without snapshots, plain `ast-grep test` fails every `invalid` case.

## Project Configuration (sgconfig.yml)

```yaml
ruleDirs:
  - rules
utilDirs:
  - utils
testConfigs:
  - testDir: rule-tests
languageGlobs:          # only for extensions ast-grep does not map itself
  html: ['*.vue', '*.svelte']
  json: ['.eslintrc']
```

## Rule Composition Cheat Sheet

| Key | Meaning |
|-----|---------|
| `pattern` | Match code structure |
| `kind` | Match AST node type |
| `regex` | Match node text (Rust regex, no look-around) |
| `nthChild` | Match the position among named siblings |
| `has` / `inside` | Contains / is within (`stopBy: end` for any depth) |
| `follows` / `precedes` | After / before a sibling |
| `all` / `any` | AND / OR over a list of rules |
| `not` | Negate one rule |
| `matches` | Use a utility rule by id |
