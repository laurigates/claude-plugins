# blueprint-curate-docs REFERENCE

## Template

Curated entries live in the project's rules directory (`structure.generated_rules_path`, default `.claude/rules/`) — `lib-[library-name].md` for libraries, `[pattern-name].md` for project patterns.

```markdown
---
paths:
  - "src/cache/**/*.ts"
---

# [Library/Pattern Name]

**Version:** X.Y.Z
**Last Updated:** YYYY-MM-DD
**Use Case:** [Why we use this in this project]

## Quick Reference

### [Common Operation 1]
\`\`\`language
# Code snippet that can be directly copied
\`\`\`

## Patterns We Use

### [Pattern Name]
[When to use this pattern]

\`\`\`language
# Full example as used in this project
# Reference: src/path/file.ts, functionName()
\`\`\`

## Configuration

\`\`\`
VAR_NAME=value
\`\`\`

## Gotchas

### Gotcha 1: [Title]
**Issue:** [What can go wrong]
**Solution:**
\`\`\`language
# Correct approach
\`\`\`

## Testing

### How to Mock
\`\`\`language
# Mocking pattern for tests
\`\`\`

## References
- [Official docs](https://...)
- [Related code](src/path/file.ts)
```

## Section Guidelines

| Section | Guidelines | Lines |
|---------|---|---|
| Quick Reference | Most common operations, copy-paste ready | 20-30 |
| Patterns We Use | Project-specific implementations with file refs | 30-50 |
| Configuration | Environment variables and project config | 10-20 |
| Gotchas | Known issues with solutions | 40-60 |
| Testing | Mocking and test patterns | 20-30 |
| References | Links to docs and related code | 5-10 |

## Line Count Target
< 200 lines total. Concise and actionable, not comprehensive documentation.

## Code Example Format

Name the file and the function:
```typescript
// Reference: src/auth/handlers.ts, login()
function login(req, res) {
  // Implementation
}
```

## Gotcha Format

Always include solution:
```
### Gotcha: Connection pool exhaustion
**Issue:** Pool defaults to 10, causes timeouts under load
**Solution:** Set pool size to CPU count × 4
```
