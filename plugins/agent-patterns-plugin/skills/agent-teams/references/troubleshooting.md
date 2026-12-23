# Agent Teams — Key Paths and Common Mistakes

Moved verbatim from [SKILL.md](../SKILL.md). Open when a message misroutes, team
or task state looks wrong, or before reviewing a team setup.

### Key Paths

| Path | Contents |
|------|----------|
| `~/.claude/teams/session-<id>/config.json` | Implicit-team state (members: name, agentId, agentType); removed when the session exits normally |
| `~/.claude/tasks/session-<id>/` | Shared task list state; kept after exit |

Address teammates by the `name` you gave them at spawn — that is the reliable
handle, independent of any on-disk layout.

### Common Mistakes

| Mistake | Correct Approach |
|---------|-----------------|
| Using agentId in `to` | Use the `name` given at spawn |
| `SendMessage` with `type`, `recipient` or `content` at the top level | `{to, summary, message}`; `type` belongs inside a structured `message` |
| Adding `isolation: "worktree"` to a teammate's spawn call | That makes it an ordinary subagent; give teammates separate files instead |
| A named subagent turned into a teammate unasked | Any named `Agent` call does while teams are on; turn teams off for that session if you want subagents only |
| Calling the removed `TeamCreate`/`TeamDelete` | The team is implicit (2.1.178); spawn with `Agent`, shut down with `shutdown_request` |
| Passing `team_name` and expecting routing | It is accepted but ignored — there is one implicit team |
| Messaging every teammate for every update | Message only the teammate that needs it |
| Polling for messages | Messages delivered automatically — just wait |
| Sending JSON status messages | Use `TaskUpdate` for status, plain text for messages |
| Sub-agent pushes to remote | Delegate push to lead orchestrator |
