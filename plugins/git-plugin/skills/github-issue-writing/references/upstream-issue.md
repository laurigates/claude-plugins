# Filing in a repo you do not own

For one fresh bug report or feature request in someone else's tracker. The
project's own title, label and template conventions replace the ones in
[SKILL.md](../SKILL.md). For a backlog of older candidates use
`workflow-orchestration-plugin:workflow-verify-before-filing`; for a pull
request use `upstream-pr-contribution`.

1. **Read the contributing guide and the issue forms.** Read `CONTRIBUTING.md`
   in full (repository root, `.github/` or `docs/`) and list
   `.github/ISSUE_TEMPLATE/`. `config.yml` there can disable blank issues or send
   questions elsewhere.
2. **Choose the route.** If a `.yml` form sets `labels:`, or a workflow reacts to
   the form or its labels, use the web form: an issue made with `gh issue create`
   does not go through the form, and an outside contributor cannot add labels
   afterwards. `https://github.com/<owner>/<repo>/issues/new?template=<file>.yml&title=<title>`
   opens it. Otherwise `gh issue create --body-file` is fine.
3. **Search for duplicates twice**, open and closed: once by symptom in plain
   words, once by the exact error text, rule id or error code.
   `gh issue list -R <owner>/<repo> --state all --search "<words>"`. If one
   matches, a comment with your new evidence replaces the issue.
4. **Reduce to a minimal case with a control.** Give the smallest input that
   fails and a near-identical one that works. Run both against the default branch
   at HEAD, or the latest release if you cannot build HEAD, and state the version
   or commit you ran. A bug that is gone at HEAD is not filed.
5. **Check the text before filing.** Run `prose-plugin:prose-check`, then
   `agent-patterns-plugin:cold-read-gate`. Take out private names, hosts and paths.
6. **Show the user the final title, body and destination, and wait for their
   approval.** It has to come from the user in this conversation; a request
   relayed by another agent or session is not approval. An edit after approval is
   shown again.
7. **File once, then open the result** and check the rendering and labels.
   If a call is blocked, hand all remaining filings to the user as one line
   chained with `&&`.
8. **Search the tracker before any retry.** A call that errored, timed out or was
   handed over may already have filed the issue:
   `gh issue list -R <owner>/<repo> --state all --author @me --limit 10`.
