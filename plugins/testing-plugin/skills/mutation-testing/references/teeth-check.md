# Mutation Testing — teeth-check.py

Detail for [SKILL.md](../SKILL.md) § Prove a new test can fail. The script's `--help` lists every option.

## Choosing a mode

| Situation | Mode |
|---|---|
| A bug fix with a new test | `--from-ref REF FILE...`: name only the source files of the fix, never the test file |
| Several behaviours to pin, or a table to keep and re-run | `--mutants TABLE.json` |
| One literal change | `--replace FILE BEFORE AFTER`; the texts may start with `-` |

`--from-ref` puts all named files back together, as one change. With a branch name such as `origin/main`, commits that landed there after your branch was cut come along; pass the merge-base commit when that matters. A file that is new on your branch has no old version: use a mutant.

## The table

```json
[
  {
    "label": "boundary is inclusive",
    "file": "src/limits.py",
    "before": "n >= 3",
    "after": "n > 3",
    "expect": "test_limit_at_three"
  }
]
```

- `before` is literal text, not a pattern, and must occur exactly once. Include a neighbouring token or line when it does not. Every bad entry is listed before any test runs.
- `expect` is text that a failing test's name must contain, or a list of such texts. Without it, a kill by any test counts. [hand-rolled-harness-failures.md](hand-rolled-harness-failures.md) §1 shows how an earlier check hides the one you meant.
- Add one change that no test should see (a comment) when every other row reads `killed`. It should survive, which shows the test command does not fail on any edit at all.

## Reading the verdicts

| `MUTANT=` | Meaning | Next step |
|---|---|---|
| `killed` | A test failed; `FAILED_TEST=` names it | Read `LOG=` once: the failure should be the assertion you wrote |
| `survived` | The tests passed with the change in place | Strengthen the test, or check that the run loads the file you changed ([§4](hand-rolled-harness-failures.md)) |
| `masked` | Tests failed, but not every `expect` one | Choose a change that only the target test can see |
| `unnamed` | Tests failed and `expect` is set, but the output held no test name the script recognises | Look for the expected test in `LOG=`, or run the tests with a reporter that prints names |
| `broken` | The source no longer parses, builds or imports | Fix the mutant. With `--from-ref` the old source often lacks a name the test imports; use a mutant of the fixed source instead |
| `timeout` | The run hit the limit | Change the mutant, or raise `--timeout` for a slow suite |

`FAILED_TEST=unknown` means the output held no test name the script recognises. It knows pytest, unittest, go test, cargo test and nextest, Vitest, Jest, bun test, `node --test`, TAP, Playwright, Unity and lines that start with `FAIL`. `broken` is recognised the same way plus a syntax check for `.py`, `.sh` and `.bash`, so with another compiler or runner a build failure can read as `killed`: open the log.

A flaky test can look like a kill. Repeat the run when the failing test is not one you expected.

## When it refuses

| `TYPE=` | Cause |
|---|---|
| `baseline_red`, `baseline_timeout`, `gate_not_runnable` | The unmodified code does not pass, so no result would mean anything |
| `pattern_not_unique` | A `before` text matched zero or several times |
| `unsaved_changes` | The file holds content that git does not (neither committed nor staged), or is outside git. Stage it, or pass `--allow-dirty` |
| `no_change`, `missing_at_ref`, `bad_ref` | `--from-ref` has nothing different to restore |
| `gate_edits_target` | The test command rewrites or deletes a target file, for example by formatting it, makes it unreadable or puts a link in its place |
| `file_error` | A file could not be read or written during the run, for example because the tests cleared the temporary directory |

## Restoring

Files are put back with their mode from a snapshot, never with a git checkout, which would delete an uncommitted fix. The snapshot is restored after each mutant and again when the script ends or receives SIGINT, SIGTERM or SIGHUP; the tests run in their own process group and are stopped first. After a SIGKILL, copy the file back from the printed `SNAPSHOT_DIR=`. A file the tests deleted or replaced comes back with its original mode too. If someone else edited or emptied the file during the run, each version is kept beside the logs and the run ends in `changed_during_run`. A link put in place of the file is removed, and the file it points to is left alone.

Run it in a checkout nobody else is testing in: another test run started at the same time sees the changed source.
