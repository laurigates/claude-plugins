# Upstream PR Contribution: Evidence

What happened on the PRs behind the sections of [SKILL.md](SKILL.md).

## Rewriting the description

Evidence (2026-12, `Ralim/IronOS#2262`): a driver split out of a T90 bring-up
claimed a clock-stretch change the diff no longer made, guarded shared code
with `#ifndef N32L40X`, and named the T90 in a device-independent driver. The
review flagged all four in one pass. `lamaalrajih/kicad-mcp#19` shipped two
runtime breaks for the same reason.

## Pacing PRs

Evidence (2026-12 audit of 190 upstream PRs): `hacksider/Deep-Live-Cam` got 31
PRs in about two days; 7 merged, 24 closed, most without a stated reason, and
the maintainer asked to "combine your Pull requests into few based on
category". `ynqa/jnv` holds 8 open PRs with no maintainer reply.

## Checking the outcome

Evidence (2026-11, `fablabnbg/inkscape-silhouette#405`): a cutter sent a new
blade-depth command reported `moving` for 10 s, which was read as "the command
works", and the issue and PR were filed. The blade's own depth indicator later
showed it landing at 9, then 6, for a requested 1. The PR went back to draft,
and a second commit added the tool-select command the depth needed.

## A template that restricts LLM-written text

Evidence (2026-12, `Ralim/IronOS#2276`): the template said "Do NOT use the
LLM to write the PR", and Claude first returned an empty template. The user
asked for a draft to verify; prose-check fixed two candidates and the cold
read caught an unexplained byte count and an unticked attestation box.

## Bots on a deadline

Evidence (2026-07, `anomalyco/opencode#39147`): I read the first 60 lines of
CONTRIBUTING.md, concluded the PR "fits their bug-fixes category", and opened
it. Two bots fired in 60 seconds — missing linked issue, missing template
sections, 2-hour auto-close. Line 180 held an Issue First Policy; line 204
held "No AI-Generated Walls of Text", which the original description was a
textbook instance of. Recovered by opening issue #39163 and rewriting to the
template at roughly half the length, but the *style* violation would have
cost the PR its reading regardless of the green checks.
