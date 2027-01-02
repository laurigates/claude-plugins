---
name: test-teeth-check
description: "Prove a new test can fail: run it without the fix or on a mutated line, then restore. Use when a test has only ever passed, checking tests have teeth, or reading a hand-rolled mutation table."
user-invocable: false
allowed-tools: Read, Edit, Write, Grep, Glob, TodoWrite
created: 2027-01-02
modified: 2027-01-02
reviewed: 2027-01-02
---

# Test Teeth Check

A test that has only ever passed may not check anything. Run it once against
code that is wrong and watch it fail.

## When to Use This Skill

| Use this skill when... | Use another skill instead when... |
|------------------------|----------------------------------|
| Proving a new test fails without the fix | Writing a test for a condition that is not true yet (`test-tripwire`) |
| Pinning a few named behaviours with one change each | Scoring a whole codebase with Stryker or mutmut (`mutation-testing`) |
| Reading or writing a hand-rolled mutation loop's CAUGHT/MISSED table | Auditing what a green suite covers (`test-strategy-review`) |

## Prove a new test can fail

`scripts/teeth-check.py` runs the test against the old source, or against small
changes, and restores the files:

```bash
# Without the fix: put the source back to REF, keep the new test
python3 "${CLAUDE_SKILL_DIR}/scripts/teeth-check.py" --from-ref origin/main src/limits.py --expect test_limit -- uv run pytest -q tests/test_limits.py

# One change, or a JSON table of {label, file, before, after, expect}
python3 "${CLAUDE_SKILL_DIR}/scripts/teeth-check.py" --replace src/limits.py 'n >= 3' 'n > 3' -- uv run pytest -q tests/test_limits.py
python3 "${CLAUDE_SKILL_DIR}/scripts/teeth-check.py" --mutants mutants.json -- bunx vitest run src/limits.test.ts
```

It runs the unmodified code first and stops if that is red. `MUTANT=killed` with
the test you wrote in `FAILED_TEST=` is the proof. `survived` means the test does
not pin the change; `masked`, `unnamed`, `broken` and `timeout` prove nothing about it. Use
it instead of a hand-written copy, edit, run and restore sequence, and quote its
`LABEL`, `MUTANT` and `FAILED_TEST` lines in the PR.

Table format, verdicts, refusals and recovery: [references/teeth-check.md](references/teeth-check.md).

## Hand-rolled harnesses report LESS than Stryker and mutmut do

When the thing under test is a **build-time check in a generator or builder**
rather than a unit test suite, mutation testing is often a hand-rolled loop:
apply a mutation, run one assertion, catch the failure.

When the check runs as a command, use `scripts/teeth-check.py`, which names the
failing test. A loop you write yourself drops the one piece of bookkeeping the
frameworks give you for free: **Stryker and mutmut tell you *which test* killed
each mutant.** A hand-rolled harness usually reports only *that something*
failed, and "something failed" is indistinguishable from "the check I am testing
failed". Four ways that goes wrong — the first three observed in one session,
the fourth in another:

Before trusting a hand-rolled harness's table, open [references/hand-rolled-harness-failures.md](references/hand-rolled-harness-failures.md): §1 an earlier check masks the one under test, §2 choosing a mutation only the target check can see, §3 import-time derived state left stale after mutating a table, §4 the mutated file was never imported (false MISSED, with the per-runtime search-path table).

### The consequence for a green table

A harness that prints CAUGHT for every mutation is often quoted as proof the
suite is sound. It proves something weaker:

> An all-CAUGHT table proves each **mutation** was caught by **some** assertion.
> It never proves the assertion you meant was the one that caught it — nor that
> any individual assertion is capable of failing.

Two cheap additions close most of the gap:

- **A deliberate no-op mutation** the harness *should* miss. A table where
  everything is CAUGHT is indistinguishable from a broken harness; one expected
  MISS tells them apart. The symmetry holds and the control does not cover it:
  an **all**-MISSED table is equally indistinguishable from a broken harness,
  and a no-op reporting MISSED as designed looks identical beside real mutations
  reporting MISSED because nothing loaded them. **Read the META/accept-all row
  first** — a hard-wired `raise` or accept-all that fails to turn the suite red
  is not a weak assertion, it is proof the harness is not running the file it
  edited (§4).
- **Assert on the message, not just the exception.** Match the mutation to an
  expected substring of the failure, so a masked result is a harness failure
  rather than a silent pass.

## See Also

- `mutation-testing` - Stryker and mutmut over a codebase, and triaging their survivors
- `agent-patterns-plugin:tool-result-traps` - Control-testing any negative that gates an action (the hard-wired `raise` is exactly that control)
