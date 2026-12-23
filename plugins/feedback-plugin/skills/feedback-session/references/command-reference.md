# feedback-session: command and flag reference

## Agentic Optimizations

| Context | Command |
|---------|---------|
| List feedback issues | `gh issue list --label session-feedback --limit 200 --json number,title,labels -q '.[]'` |
| Search for duplicates | `gh issue list --label session-feedback --limit 200 --search "keyword" --json title -q '.[].title'` |
| Detect IaC label signals | `gh label list --limit 500 --json name,description --jq '.[].description'` |
| Check label exists | `gh label list --limit 500 --json name -q '.[].name'` |
| Create label | `gh label create name --description "desc" --color "hex"` |
| Directory for body files | `mktemp -d` |
| Create issue (with target) | `gh issue create -R owner/repo --title "t" --label "l1,l2" --body-file "$BODY_DIR/1.md"` |
| Create issue (no labels) | `gh issue create -R owner/repo --title "t" --body-file "$BODY_DIR/1.md"` |
| Infer current repo | `gh repo view --json nameWithOwner -q '.nameWithOwner'` |

## Quick Reference

| Flag | Description |
|------|-------------|
| `--dry-run` | Show findings without creating issues |
| `--confirmed` | Caller pre-approved filing: skip Step 4; IaC-managed labels mean filing without the session labels, not a question |
| `--bugs-only` | Only bug reports |
| `--enhancements-only` | Only enhancement suggestions |
| `--positive-only` | Only positive feedback |
| `--target-repo <owner/repo>` | File issues against a different repo (e.g. plugin source) |
| `-R <owner/repo>` | Alias for `--target-repo` |
| `[plugin-name]` | Scope to specific plugin |
| `<freeform prose>` | Explicit seed finding(s) to file; coexists with flags |
