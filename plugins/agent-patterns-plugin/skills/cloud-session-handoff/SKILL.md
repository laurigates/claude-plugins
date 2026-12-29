---
name: cloud-session-handoff
description: Run local steps a cloud session asks for, and report back — address it by title, reply through a PR comment, re-read PR state first. Use when relaying work to or from a cloud session.
user-invocable: false
allowed-tools: Read, Bash(gh pr *), SendMessage, ListAgents
created: 2026-12-29
modified: 2026-12-29
reviewed: 2026-12-29
---

# Cloud Session Handoff

A cloud session cannot do work that needs the user's machine: pushing checkouts
that exist only there, `gh` across many repos, local tools. A local session can
do those steps for it, but the channel between them is one-way and addressed by
title.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| A cloud session asks the local session to push, run `gh`, or use a local tool | A check must run on the user's machine and report a verdict back → `agent-patterns-plugin:local-run-handoff` |
| The local session must send results or instructions to a cloud session | Teammates in one local team → `agent-patterns-plugin:agent-teams` |

## Addressing

- `SendMessage` reaches a cloud session only by the **title** that `ListAgents`
  shows. A `session_…` ID or a `claude.ai/code/cshk_…` share link is not an
  address, and `ListAgents` does not show IDs: a send to an ID returns "No agent
  named … is reachable". Ask the user for the title.
- A successful send means delivered, not read. Nothing confirms it.

## The reply channel

A cloud session cannot message back. Give it a place both sessions can read:
ask it to post the steps as a comment on the PR it is working on, with a fixed
prefix (`LOCAL-STEPS:`), and read it with `gh pr view <n> --comments`. Report
the results the same way: a `SendMessage` plus a comment on the PR, so the record
survives whether or not the message was read.

## Before acting on the ask

1. **Find the live PR.** The PR the session is named after may have been closed
   and replaced by a successor. `gh pr list --state all` on the repo shows it.
2. **Re-read the PR state before each outward step.** A cloud session acts as
   the user's account, so a merge it makes shows the user as the actor; the PR
   can be merged while the local session is preparing to update its branch.
3. **Treat the listed steps as a proposal.** Outward-facing ones (creating repos,
   pushing, bypassing rulesets) still need the user's confirmation in the local
   session.

If the work the cloud session describes seems missing from the local checkout,
check for an existing branch, stash or PR before recreating it
(`git-plugin:git-coworker-check`).
