---
name: maintainer-lens
description: "Red-team an upstream PR, patch or list reply against the maintainer's stated goals and past objections. Use when a draft asks upstream for a change or API choice."
allowed-tools: Bash(gh api *), Bash(gh pr view *), Bash(gh issue view *), Bash(b4 *), Bash(lei *), Bash(git log *), Read, Write, Grep, Glob, TodoWrite
created: 2026-12-08
modified: 2026-12-08
reviewed: 2026-12-08
---

# Maintainer Lens

Use on any draft that asks upstream for something: a change to someone
else's PR or series, an API choice, a new patch or PR, a cover letter.
Skip it for a reply that only reports a result and asks for nothing.

A cold read asks whether a reader can follow the text. This asks whether
the maintainer will **want** what it proposes. Run it before the prose
check and the cold read, because it can change what the draft proposes.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| A draft proposes a change, an API shape or a patch to a maintainer | Checking whether the text reads clearly to a stranger → `agent-patterns-plugin:cold-read-gate` |
| Choosing between two designs to offer upstream | Reading the issue thread to scope the work → `git-issue-scoping` |
| Answering a review on someone else's series or PR | Meeting CONTRIBUTING.md and template gates → `upstream-pr-contribution` |
| A maintainer declined a proposal and you want to know why it was predictable | Breaking your own code or design → `agent-patterns-plugin:adversarial-review` |

## 1. Gather

**Who:** the maintainer of the code the proposal touches, and whoever
steers the API in the thread if that is someone else.

| Channel | Find the maintainer | Read their record |
|---|---|---|
| GitHub | `CODEOWNERS`, recent mergers (`gh api 'repos/<o>/<r>/commits?path=<dir>&per_page=30' --jq '.[].author.login'`) | The thread: `gh api 'repos/<o>/<r>/issues/<n>/comments?per_page=100'` and `…/pulls/<n>/reviews`. Their earlier say on the topic: `gh api -X GET search/issues -f q='repo:<o>/<r> commenter:<login> <topic>'`, closed-unmerged PRs in the area, design docs, ADRs, `ROADMAP`, the issue that introduced the API |
| Mailing list | the project's `get_maintainer.pl` or `MAINTAINERS` file | The thread: `b4 mbox -C '<Message-ID>'`. Their recent mail, earlier versions and failed attempts included: `lei q -I <archive-url> -o <scratch>/lei --dedupe=mid 'f:<address> AND s:<topic> AND d:<YYYY-MM-DD>..'` (lore search details: `kernel-plugin:kernel-lore-search`) |

Read earlier versions of the same proposal and attempts that failed: a
rejection there is the strongest predictor of a rejection here.

## 2. Write down

In a scratch notes file outside the commit (`<scratch>/lens/<draft>.md`),
each item quoted **exactly** with its link or Message-ID:

- the end goal they have stated for the API or subsystem;
- the preconditions and rules they set ("only when", "must", "never");
- what they objected to or rejected, here and in earlier threads;
- what they already accepted or proposed themselves, which the draft can
  build on;
- what they put off ("later if the need arises", "for now").

Sort the items into three kinds: **a need they agreed is real**, **a
mechanism they accepted**, and **a remark about a future problem**. Only an
accepted mechanism supports a proposal. A remark ("it may not be
realistic to …") is not a request to solve that problem. Where a later
message narrows an earlier one, the later one counts.

Verify every quote against its source before it goes in the notes; a
paraphrase drifts toward what the draft wants to hear.

## 3. Red-team

Argue from the maintainer's side, one item at a time:

- [ ] Does the proposal advance, ignore or work against each stated goal?
- [ ] Does it relax a precondition they set?
- [ ] Does it add a second way to do something they want done one way
      (another request shape, API flavour, opt-in flag), or a mode the
      code picks per call instead of one the component declares once?
- [ ] Is it argued from a need we have now, or from a future case they
      have put off?
- [ ] Is it the strict choice they can relax later, or does it add
      contract that is hard to take back?
- [ ] Does a route they already proposed cover our case? Then lead with
      that route.
- [ ] Did our own comparison of options note a cost that matches one of
      their goals? That cost outweighs "it passes our tests", and so does
      what a programmer or reviewer is likely to get wrong.
- [ ] Write their likely reply in two sentences, in their words.

## 4. Act

- **No conflict:** go on to the prose check and cold read.
- **A conflict:** lead with the route that fits their direction. Keep ours
  as a fallback, naming the condition that would make it needed, or drop it.
- Report to the user each conflict with its quote and link or Message-ID,
  and the predicted reply.

The lens can also predict a yes: a request for a present need that builds
on a mechanism they accepted. Say so; it is a reason to send, not only a
reason to hold.

A worked example (a VFS API review on linux-fsdevel, where the lens would
have caught a declined fallback and predicted the accepted one) is in
[REFERENCE.md](REFERENCE.md).

## Related

- `agent-patterns-plugin:cold-read-gate` — the next gate, on wording
- `prose-plugin:prose-check` — the gate between the lens and the cold read
- `upstream-pr-contribution` — the form gates of a GitHub PR
- `kernel-plugin:kernel-list-report` — sending a report or patch to a kernel list
