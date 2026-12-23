# Commands and Errors

Moved verbatim from `SKILL.md`. Read when an API call fails, or for the compact command per operation.

## Error Handling

| Error | Cause | Action |
|-------|-------|--------|
| 404 on sub_issues endpoint | Sub-issues not enabled for repo | Report: "Sub-issues are not available for this repository. Enable them in repository settings." |
| 404 on dependencies endpoint | Issue dependencies feature not enabled for repo/org | Report: "Issue dependencies are not available for this repository. Ask an owner to enable them under Repository settings → Features → Issues." |
| 422 on add sub-issue | Issue already a sub-issue or circular reference | Report the specific error |
| 422 on add dependency | Circular dependency, already linked, or self-reference | Report the specific error |
| Issue not found | Invalid issue number | Report which issue number was not found |

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick sub-issue status | `gh issue view N --json title,subIssuesSummary` |
| List sub-issues | `gh api repos/{o}/{r}/issues/{N}/sub_issues --jq '.[].number'` |
| Add sub-issue | `gh api repos/{o}/{r}/issues/{N}/sub_issues -F sub_issue_id=<id>` |
| Remove sub-issue | `gh api -X DELETE repos/{o}/{r}/issues/{N}/sub_issue -F sub_issue_id=<id>` |
| List blockers | `gh api repos/{o}/{r}/issues/{N}/dependencies/blocked_by --jq '.[].number'` |
| List blocked-by-me | `gh api repos/{o}/{r}/issues/{N}/dependencies/blocking --jq '.[].number'` |
| Add blocker | `gh api repos/{o}/{r}/issues/{N}/dependencies/blocked_by -F issue_id=<id>` |
| Remove blocker | `gh api repos/{o}/{r}/issues/{N}/dependencies/blocked_by/{dep_id} -X DELETE` |
| Resolve the integer id | `gh api repos/{o}/{r}/issues/{N} --jq '.id'` |

## Native gh Flags

Newer `gh` releases take issue numbers or URLs directly, without the id lookup
(present in 2.108, absent in 2.89). Probe first:

```bash
gh issue edit --help   # lists --add-blocked-by when supported
```

| Task | Command |
|------|---------|
| Create under a parent | `gh issue create --title "..." --body-file <file> --parent <N>` |
| Create with a blocker | `gh issue create --title "..." --body-file <file> --blocked-by <N>` |
| Add or remove a sub-issue | `gh issue edit <parent> --add-sub-issue <N>` / `--remove-sub-issue <N>` |
| Set or clear the parent | `gh issue edit <N> --parent <P>` / `--remove-parent` |
| Add or remove a blocker | `gh issue edit <N> --add-blocked-by <B>` / `--remove-blocked-by <B>` |
| Add or remove a blocked issue | `gh issue edit <N> --add-blocking <B>` / `--remove-blocking <B>` |
