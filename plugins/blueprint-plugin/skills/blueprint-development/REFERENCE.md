# blueprint-development REFERENCE

Reference material for rule generation, command creation, and detailed implementation guidance for Blueprint Development.

## Extraction Patterns

### Architecture Pattern Extraction

Extract from PRD "Technical Considerations" or "Architecture" sections:

- Project structure and module organization
- Dependency injection patterns
- Error handling approaches
- Module boundaries and layering conventions
- Code organization and file naming conventions
- Integration patterns for external services/databases

### Testing Strategy Extraction

Extract from PRD "TDD Requirements" or "Success Criteria" sections:

- TDD workflow specification (RED → GREEN → REFACTOR)
- Test types to implement (unit, integration, e2e)
- Test structure and directory organization
- Mocking patterns and isolation strategies
- Coverage requirements and minimum percentages
- Test command and runners

### Quality Standard Extraction

Extract from PRD "Success Criteria", "Code Review", or "Quality" sections:

- Code review checklist items
- Performance baselines and targets
- Security requirements (OWASP, validation, authentication)
- Style and formatting standards
- Documentation requirements
- Dependency management policies

### Implementation Guide Extraction

Extract from PRD "Functional Requirements" and "Technical" sections:

- API endpoint design patterns
- UI component architecture (if applicable)
- Database operation patterns
- External service integration patterns
- Data flow and state management patterns

## Rule Templates

### Architecture Patterns Rule Template

```markdown
# Architecture Patterns

> Architecture patterns and code organization for [project name]. Defines how code is structured, organized, and modularized in this project.

## Project Structure

[Describe directory organization, module boundaries, layering. Include file tree example.]

## Design Patterns

[Document architectural patterns used: MVC, layered, hexagonal, etc. Include code examples.]

## Dependency Management

[How dependencies are injected, managed, and organized. Show injection pattern examples.]

## Error Handling

[Centralized error handling, error types, error propagation. Show error handling pattern examples.]

## Code Organization

[File naming conventions, module boundaries, separation of concerns. Show example directory structure.]

## Integration Patterns

[How external services, databases, APIs are integrated. Include integration examples.]
```

### Testing Strategies Rule Template

```markdown
# Testing Strategies

> TDD workflow, testing patterns, and coverage requirements for [project name]. Enforces test-first development and defines testing standards.

## TDD Workflow

Follow strict RED → GREEN → REFACTOR:
1. Write failing test describing desired behavior
2. Run test suite to confirm failure
3. Write minimal implementation to pass
4. Run test suite to confirm success
5. Refactor while keeping tests green

## Test Structure

[Directory organization, naming conventions, test types.]

## Test Types

### Unit Tests
[What to unit test, mocking patterns, isolation strategies. Include example test.]

### Integration Tests
[What to integration test, test database setup, external service handling. Include example test.]

### End-to-End Tests
[User flows to test, test environment setup, data seeding. Include example test if applicable.]

## Mocking Patterns

[When to mock, what to mock, mocking libraries and conventions. Include mocking examples.]

## Coverage Requirements

[Minimum coverage percentages, critical path requirements, edge case coverage.]

## Test Commands

[How to run tests, watch mode, coverage reports, debugging tests.]

**Project test commands:**
- Run all tests: [command]
- Watch mode: [command]
- Coverage report: [command]
- Debug specific test: [command]
```

### Quality Standards Rule Template

```markdown
# Quality Standards

> Code review criteria, performance baselines, security standards, and quality gates for [project name]. Enforces project quality requirements.

## Code Review Checklist

- [ ] All functions have tests (unit and/or integration)
- [ ] Input validation on all external inputs
- [ ] Error handling doesn't leak sensitive information
- [ ] No hardcoded credentials or secrets
- [ ] [Project-specific checklist items]

## Performance Baselines

[Specific performance targets from PRD]
- [Metric 1]: [Target]
- [Metric 2]: [Target]

## Security Standards

[Security requirements from PRD]
- [Security requirement 1]
- [Security requirement 2]

## Code Style

[Formatting, naming conventions, documentation standards. Include examples.]

## Documentation Requirements

[When and what to document.]

## Dependency Management

[Versioning, security updates, license compliance.]
```

### Implementation Guides Rule Template

```markdown
# Implementation Guides

> Step-by-step guides for implementing specific feature types in [project name]. Provides patterns for APIs, UI, data access, and integrations.

## API Endpoint Implementation

### Step 1: Write Integration Test
[Template for API test - write test first]

### Step 2: Create Route
[Route definition pattern for your framework]

### Step 3: Implement Controller
[Controller pattern with error handling and validation]

### Step 4: Implement Service Logic
[Service layer pattern with business logic]

### Step 5: Add Data Access
[Repository/data access pattern]

## [Feature Type 2] Implementation

[Step-by-step pattern specific to project]

## Database Operations

[Pattern for database queries, transactions, migrations]

## External Service Integration

[Pattern for integrating with third-party APIs/services]

## [Additional Patterns]

[Any other common implementation patterns in the project]
```

## Workflow Command Template

For a workflow the project has and no plugin covers. Path: `.claude/skills/<command-name>/SKILL.md`.

```markdown
---
name: <command-name>
description: "<What it does>. Use when <trigger>."
allowed-tools: Read, Bash(<project command> *)
---

<One sentence: the goal of the workflow>

1. Run `<exact project command>`
2. If it fails: <what to read, what to fix, when to stop>
3. <Next step>

Report:
- <Result>
- <Next steps>
```

## Rule Generation Guidelines

### Be Specific and Actionable

Use precise, actionable guidance with concrete references:

**Good**: "Use constructor injection for services, following the pattern in `services/authService.js:15-20`"

**Good**: "All API endpoints must have integration tests with valid input, invalid input, and authorization test cases"

### Include Code Examples

Every pattern should include a code example showing:
- What the pattern looks like in practice
- File location reference
- Line number reference (if applicable)

### Document Rationale

For architecture and technical decisions, include:
- Why this pattern was chosen
- What alternatives were considered
- What trade-offs were made
- When to deviate from the pattern

### Use Imperative Language

Rules should be behavioral guidelines that Claude follows:
- Use imperative language: "Use...", "Follow...", "Ensure..."
- Be specific about when the rule applies
- Include examples of correct behavior

### Keep Rules Focused

Each rule file should have a single concern:
- **Architecture patterns**: Structure and organization
- **Testing strategies**: How to test
- **Implementation guides**: How to implement features
- **Quality standards**: What defines quality

## Command Generation Guidelines

### Make Commands Autonomous

Commands should:
- Run without user input (except explicit prompts)
- Read necessary context automatically
- Report clearly what was done
- Suggest next steps

### Provide Clear Output

Commands should report:
1. What was analyzed
2. What was done
3. What the results are
4. What to do next

### Handle Errors Gracefully

Commands should detect common issues:
- Missing files or directories
- No PRDs found
- Invalid project structure
- Test command not found

Report errors clearly and suggest fixes.

## GitHub Work Order Integration

Work orders can be linked to GitHub issues for transparency and cooperative development.

### Why GitHub Integration?

| Benefit | Description |
|---------|-------------|
| **Transparency** | Team members see work in progress via GitHub issues |
| **Collaboration** | Comments, mentions, and discussions on issues |
| **Traceability** | Commits and PRs link to issues automatically |
| **Project management** | Issues integrate with GitHub Projects, milestones |

### Workflow Modes

**Default (GitHub-first)**:
```bash
/blueprint:work-order
# Creates local markdown + GitHub issue
# Issue has `work-order` label
# Work-order links to issue number
```

**Local-only (offline/private)**:
```bash
/blueprint:work-order --no-publish
# Creates local markdown only
# Can publish later manually
```

**From existing issue**:
```bash
/blueprint:work-order --from-issue 123
# Fetches issue #123
# Creates local work-order with context
# Updates issue with work-order link
```

### Label Setup

Create the `work-order` label in repositories using this methodology:
```bash
gh label create work-order --description "AI-assisted work order" --color "0E8A16"
```

### Completion Workflow

1. **Execute work-order** following TDD workflow
2. **Create PR** with `Fixes #N` in the body (where N = issue number)
3. **Merge PR** - Issue auto-closes
4. **Move work-order** to `completed/` directory

### Work Order File Format

The template is in [the blueprint-work-order skill](../blueprint-work-order/SKILL.md).

### When to Use Each Mode

| Scenario | Mode |
|----------|------|
| Team project, need visibility | Default (creates issue) |
| Solo exploration, quick prototype | `--no-publish` |
| Issue already exists from discussion | `--from-issue N` |
| Offline development | `--no-publish` |

## Testing Generated Rules and Commands

### 1. Verify Rules Are Applied

Test that Claude applies rules in relevant contexts:
- When discussing architecture, architecture-patterns rule should guide behavior
- When writing tests, testing-strategies rule should guide behavior
- When implementing features, implementation-guides rule should guide behavior
- When reviewing code, quality-standards rule should guide behavior

### 2. Verify Commands Work

Run each generated command once and check that its steps and its report match what happened.

### 3. Verify Rules Guide Correctly

Manually check that:
- Architecture patterns match PRD technical decisions
- Testing strategies match PRD TDD requirements
- Implementation guides match PRD API/feature designs
- Quality standards match PRD success criteria

### 4. Refine as Needed

During initial project development:
- Rules may need refinement as patterns emerge
- Commands may need adjustment based on actual workflow
- Update rules and commands iteratively
