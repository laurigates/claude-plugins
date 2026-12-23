# blueprint-work-order — GitHub Publishing

Read unless `--no-publish` is set.

## Step 7 — create the issue and capture its number

`gh issue create` fails when the label is missing, so create it first (this fails
harmlessly when it exists):

```bash
gh label create work-order --description "AI-assisted work order" --color "0E8A16"
```

Write the body to a scratch file outside the repository. Keep the three `##`
headings: the level-3 execution workflow parses them and refuses an issue
without `## Objective`, `## TDD Requirements` and `## Success Criteria`.

```markdown
**ID**: WO-NNN
**Local Context**: `docs/blueprint/work-orders/NNN-task-name.md`

## Related Documents
- **Implements**: {PRP-NNN or PRD-NNN}
- **Related ADRs**: {list of ADR-NNNN}

## Objective
[One-line objective from work order]

## TDD Requirements
- [ ] Test 1: [description]
- [ ] Test 2: [description]

## Success Criteria
- [ ] [Criterion 1]
- [ ] [Criterion 2]

---
*AI-assisted development work order. See linked file for full execution context.*
```

`gh issue create` prints the new issue's URL; its last segment is the number:

```bash
url=$(gh issue create --title "[WO-NNN] [Task Name]" --body-file "<body file>" --label "work-order")
echo "${url##*/}"
```

## GitHub integration notes

### Completion Flow
1. Work completed on work-order
2. PR into the default branch created with `Fixes #N` in its body
3. Work-order moved to `completed/` directory
4. Issue auto-closes when PR merges

### Label Convention
The `work-order` label identifies issues created from this workflow.

### Offline Mode
Use `--no-publish` when:
- Working offline
- Private experimentation
- Issue visibility not needed

Can publish later by manually creating issue and updating work-order file.
