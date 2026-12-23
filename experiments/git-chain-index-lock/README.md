# git-chain-index-lock

Counts how often `git add X && git commit` fails on `.git/index.lock`, with and
without a second process writing the index.

Not a plugin: not in the marketplace, not versioned by release-please.

## Why

`bash-safety.sh` blocked a sequential `git add … && git commit` (exit 2) and asked
for two separate calls. The weekly friction report of 2026-12-14 found the block
in 44% of sessions (#4072). A block is for safety, a nudge for style
(`.claude/rules/hook-block-vs-nudge.md`), so the question is whether the chain
can cause a lock collision at all, and whether separate calls avoid one.

## Findings

2026-12-23, git 2.43.0 on Linux, 1,000 commits per arm:

| Arm | Second process | Calls | `index.lock` failures |
|---|---|---|---:|
| `alone` | none | chained | 0 |
| `alone-hook` | none; a pre-commit hook runs `git add -u` | chained | 0 |
| `status-chained` | loops `git status` | chained | 110 |
| `writer-chained` | loops `git add` | chained | 143 |
| `writer-separate` | loops `git add` | separate, 50 ms apart | 153 |

No arm had any other failure.

1. The chain does not collide with itself.
2. With a second index writer, separate calls failed about as often as chained
   ones, so splitting the chain did not protect against that writer.

The block was removed on this evidence (decided 2026-12-23, #4072).

Limits: one git version, one platform, one run. The second process loops without
a pause, so the failure rates of the last three arms are far above what an
editor or a parallel tool call would cause. Only the comparison between them
carries over. fsmonitor was not tested. The script commits with a pathspec
(`git commit … -- file`), which builds a temporary index beside the real one. The
plain form behaves alike: with `-- file` removed, 300 commits per arm gave 0, 0,
33, 35 and 42 failures in the order of the table, and no other failure.

## Run

```sh
just git-chain-index-lock::run        # 1,000 commits per arm
just git-chain-index-lock::run 100    # quick look
```
