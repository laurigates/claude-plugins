---
created: 2026-03-02
modified: 2026-12-23
reviewed: 2026-09-02
paths:
  - "**/skills/**"
  - "**/SKILL.md"
---

# Skill Execution Structure

User-invocable skills must be structured so the model **executes immediately** upon invocation, rather than summarizing or narrating the skill content.

## The Problem: Narration Instead of Execution

When a skill reads like a specification document, the model summarizes what it could do instead of doing it. This is the most common skill authoring mistake.

**Symptoms:**
- Model loads the skill and says "I see this skill handles X, Y, Z. What would you like me to do?"
- Model describes the phases/steps instead of executing them
- Model asks the user to choose an action that the skill already defines

## Anti-Patterns

### Phase-based narration

```markdown
## Workflow

### Phase 1: Current State Detection

Check for existing configuration:

| File | Purpose | Status |
|------|---------|--------|
| `.config.json` | Project config | EXISTS / MISSING |

### Phase 2: Analysis

For existing config, analyze:
- [ ] File exists and is valid JSON
- [ ] Required fields present
```

This reads as a description of what phases exist, not as instructions to execute.

### Descriptive checklists

```markdown
**Currently Installed Servers:**
List each server with:
- Name
- Command type
- Required environment variables
- Status (configured / missing)
```

This describes what to list without commanding the model to actually do it.

## Correct Pattern

### Imperative execution directive

Start the execution section with a clear command:

```markdown
## Execution

Execute this configuration workflow:

### Step 1: Detect current state

Read `.config.json` and check if it exists:

1. If exists, parse and validate JSON structure
2. If missing, note for creation in Step 3
```

### Key structural elements

| Element | Purpose | Example |
|---------|---------|---------|
| Imperative opener | Tells model to act NOW | "Execute this workflow:", "Run this check:" |
| `## Context` with backticks | Auto-populates runtime state | `!`\``git status --porcelain`\`` |
| `## Parameters` | Defines argument parsing | "Parse `$ARGUMENTS` for flags:" |
| `## Execution` or `## Your task` | The action section | "Execute this X workflow:" |
| Numbered steps with verbs | Actionable instructions | "1. Read the config file", "2. Validate the JSON" |
| Goal + constraints + verification | For judgment work (review, triage, planning) | "Produce X. Constraints: … Done when: …" |

Numbered steps belong to *fragile, order-sensitive* operations (git surgery, migrations, exact CLI sequences). For judgment tasks, state the goal, the constraints, and how to verify, then let the model choose the order — step ladders written for older models are often too prescriptive for Fable 5.1 and reduce output quality (Fable 5.1 migration guide). The imperative opener stays in both shapes; it is what prevents narration.

### Context section with runtime detection

```markdown
## Context

- Config file: !`test -f .mcp.json && echo "EXISTS" || echo "MISSING"`
- Current servers: !`cat .mcp.json 2>/dev/null | jq -r '.mcpServers | keys[]' 2>/dev/null`
- Git tracking: !`grep -q '.mcp.json' .gitignore 2>/dev/null && echo "IGNORED" || echo "NOT IGNORED"`
```

This gives the model actual data to work with rather than telling it to go discover state.

### Parameter parsing section

```markdown
## Parameters

Parse these from `$ARGUMENTS`:

- `--check-only`: Report status without making changes
- `--fix`: Apply changes without prompting
- `--server <name>`: Target specific server (repeatable)
```

## Restructuring Workflow

When fixing an affected skill:

1. **Add `## Context` with backtick commands** — auto-detect state before execution
2. **Add `## Parameters`** — explicit argument parsing instructions
3. **Replace `## Workflow` with `## Execution`** — use imperative opener
4. **Change "Phase N:" to "Step N:" with verb** — "Step 1: Detect state" not "Phase 1: State Detection"
5. **Move reference data to REFERENCE.md** — JSON configs, full option tables, example reports
6. **Keep execution steps concise** — each step says what to DO, references REFERENCE.md for details

## Reference Data Extraction

Large data blocks interrupt the execution flow. Move them to `REFERENCE.md`:

| Keep in SKILL.md | Move to REFERENCE.md |
|-------------------|---------------------|
| Step-by-step execution flow | Full server configuration JSON blobs |
| Inline decision logic | Complete environment variable tables |
| Quick reference flags table | Example report templates |
| Core server list (2-3 items) | Full server registry |

Reference with: `Use server configurations from [REFERENCE.md](REFERENCE.md).`

## Before/After Example

**Before (narrates):**
```markdown
## Workflow

### Phase 1: Detection
Check if config exists.

### Phase 2: Analysis
Analyze current configuration.

### Phase 3: Report
Generate compliance report.
```

**After (executes):**
```markdown
## Execution

Execute this configuration check:

### Step 1: Detect current state

Read `.config.json`. If it exists, proceed to Step 2. If missing, report "No configuration found" and offer to create one.

### Step 2: Analyze configuration

Parse the JSON and validate:
1. Check for required `servers` key
2. List each server with its status
3. Flag missing environment variables

### Step 3: Report results

Print a summary table of findings and recommend fixes.
```

## Confirmation Gates: AskUserQuestion, Not Freeform y/n

When a skill pauses for user confirmation before writing, use
**AskUserQuestion** — never end the turn on a freeform text question
("Apply? (y/n)").

Ending the turn to await a typed reply fires every `Stop` hook *between
the question and the answer*. A blocking Stop hook (a nudge, a
completeness gate) then injects content mid-confirmation, forcing the
next agent turn to restate the pending question alongside the injected
ask — observed live on 2026-06-10 when a distill nudge split
`/session-wrap`'s apply gate into a tangled double-question.
`AskUserQuestion` keeps the turn open: no Stop event fires, so the race
is structurally impossible. The user can still adjust via the built-in
"Other" option.

### Harnesses without the tool

pi, OpenCode and Antigravity load the same `SKILL.md` and have no tool named
`AskUserQuestion` of their own (#4006; the pi adapter adds one, see
`docs/pi-export.md` § Asking the user). A skill that asks states what to do
there, once, next to its first gate. The sentence goes in the skill, because a
plugin does not ship this rule:

> Where `AskUserQuestion` is unavailable, use the harness's own question tool,
> or ask in plain text and end the turn.

Asking in plain text brings the race back, so the skill:

- writes nothing before the answer;
- puts the question last in the reply, with numbered options and the
  recommended one first;
- treats a nudge that arrives before the answer (a `Stop` hook, or pi's end
  offer on `agent_settled`) as not an answer: it keeps the question open and
  repeats it at the end of that turn. pi's end offer stays silent once
  `session-wrap`, `session-end` or `session-distill` is loaded.

`scripts/check-ask-user-fallback.sh` fails a new skill without the sentence.
Skills that predate it are listed in `scripts/ask-user-fallback-baseline.txt`;
when you edit one of them, add the sentence and run the script with
`--update-baseline`.

Canonical examples: `plugins/session-plugin/skills/session-wrap` (Step 3) and
`plugins/session-plugin/skills/session-end` (Step 3). Hook-side counterpart:
`hooks-reference.md` § Stop-Hook Nudges.

## Checklist

- [ ] A skill that asks says what to do where `AskUserQuestion` is unavailable
- [ ] Has imperative opener ("Execute this...", "Run this...", "Perform this...")
- [ ] Uses `## Context` with backtick commands for runtime detection
- [ ] Uses `## Parameters` for argument parsing
- [ ] Uses `## Execution` or `## Your task` (not `## Workflow`)
- [ ] Steps use imperative verbs ("Read", "Check", "Create", "Parse")
- [ ] Reference data extracted to REFERENCE.md
- [ ] Execution section is the first major section after Context/Parameters
- [ ] Confirmation pauses use `AskUserQuestion`, never a turn-ending freeform "(y/n)" question
