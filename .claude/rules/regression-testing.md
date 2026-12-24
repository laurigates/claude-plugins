---
created: 2026-02-26
modified: 2026-11-07
reviewed: 2026-09-23
paths:
  - "**/skills/**"
  - "scripts/**"
---

# Regression Testing for Script Checks

When you fix a skill quality issue, a context command bug, or a skill body corruption problem, you **MUST** add a regression check to prevent the same issue from recurring.

## Rule

> **Every bug fix to a SKILL.md file must be accompanied by a new regression check in the appropriate script.**

This ensures the CI catches the same class of problem in any future skill, not just the one you just fixed.

## Semantic vs. syntactic gates

A regression check has two layers, and both matter:

| Gate | Asks | Catches | Misses |
|------|------|---------|--------|
| **Syntactic** | Does the file parse? Is the YAML schema valid? Does the frontmatter have the required fields? | Truncated files, broken YAML, missing fields | A description that parses but no longer triggers auto-invocation; an error enum that compiles but drops a user-facing code; a response shape that validates but omits a contract field |
| **Semantic** | Does the artefact still carry the **intent** it was designed for — the trigger phrase, the contract field, the invariant the consumer depends on? | Bulk-edit drift where an agent "tightens" prose and silently breaks downstream matchers | Pure parse failures (covered by the syntactic gate) |

Syntactic-only gates are easy to write and feel like coverage, but bulk-edit agents reliably produce syntactically-valid output that violates semantic invariants. The auto-invocation matcher does not care that the YAML parses; it cares that the literal trigger phrase is present.

**Canonical example (issue #1278):** `scripts/audit-skill-descriptions.py --strict-all` is a semantic gate — it checks that auto-invokable descriptions contain the literal `Use when` substring (the matcher's only trigger). In a 68-skill bulk edit, four of six refactor subagents replaced `Use when...` with `Use to...` / `Use for...`. Every output was YAML-valid; agent self-reports said "done"; pre-edit reviews approved the diffs. The semantic gate fired:

> `68 auto-invokable skills need description fixes / Audited 706 skills across 41 plugins`

Without it, all 68 unmatchable descriptions would have shipped silently.

### Required pattern

When you author a regression script for a class of bulk-edit risk (descriptions, error enums, exit codes, response shapes, format versions), the script **MUST** encode the *semantic invariant*, not just the *syntactic shell*. A frontmatter parser is not enough; a `Use when` substring check is.

### Script-design checklist

Your regression script should answer:

| Question | Why |
|----------|-----|
| (a) Does the artefact still parse? | Syntactic floor — necessary, not sufficient |
| (b) Does it still carry the trigger / contract / invariant it was designed for? | The semantic question that bulk-edit agents reliably break |
| (c) Is the failure message actionable enough that an agent can self-repair? | A pre-commit failure that emits `--json` lets a follow-up agent enumerate paths, repair, and re-run without human relay |
| (d) Can it run beside another test? | CI runs `run-skill-script-tests.sh --jobs "$(nproc)"`, so a fixed `/tmp` path, a fixed port or a write under the repo root collides; use `mktemp -d` |

The audit script in this repo is the canonical example — it pairs a human report with `--json` output for scriptable repair. PR #1314 bakes that same audit into `plugins/agents-plugin/agents/refactor.md` as a mandatory post-pass, so the refactor agent self-verifies before reporting completion.

## Where to Add the Check

| Problem Type | Add Check To |
|-------------|-------------|
| Context command antipattern (API calls, shell operators) | `scripts/lint-context-commands.sh` |
| Skill body structure corruption (spurious headings, leaked frontmatter) | `scripts/plugin-compliance-check.sh` → `check_skill_body()` |
| Frontmatter field missing or malformed | `scripts/plugin-compliance-check.sh` → `check_skill_frontmatter()` |
| Description fails auto-invocation matching (missing/empty, or no "Use when..." trigger) | `scripts/plugin-compliance-check.sh` → `check_skill_descriptions()` (delegates to `scripts/audit-skill-descriptions.py`) |
| Skill size exceeding limit | `scripts/plugin-compliance-check.sh` → `check_skill_size()` |
| Blueprint upgrade target drift (migrations added without updating `blueprint-upgrade`) | `scripts/check-blueprint-upgrade-target.sh` |
| Hyphenated taskwarrior tag names in plugin docs (parser silently swallows them) | `scripts/lint-taskwarrior-tags.sh` |
| Plugin agent body missing `## Tool Selection` section (agents re-discover hook-blocked idioms) | `scripts/check-agent-tool-selection.sh` |
| A plugin agent that grants Edit or Write, or the dispatch brief templates, lacks the read-before-edit line (subagents edit files only the parent read, #4073) | `scripts/check-agent-tool-selection.sh`, `scripts/tests/test-check-agent-tool-selection.sh` |
| A looping skill loses its independent stop condition or compact-state-packet fields (checkpoint plan drops `Verifier result`/`Changed since last run`/`Exit condition`/the independent-verifier step, or a sibling skill loses its `loop-integrity.md` cross-reference) | `scripts/check-loop-integrity.sh --strict` (+ `scripts/tests/test-check-loop-integrity.sh`); wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` (self-test + run). See `.claude/rules/loop-integrity.md` |
| Plugin agent `model:` leaves the task-shape tiers (`inherit` or an unknown model), a `model: sonnet` agent has no explicit `effort:`, or a `model: haiku` agent is not a lean read-only reader (`omitClaudeMd: true`, `tools` limited to Read/Grep/Glob, explicit effort) | `scripts/check-agent-model.sh` (+ `scripts/tests/test-check-agent-model.sh` case J) |
| A plugin agent sets `maxTurns` but has no `## Turn Budget` section, so the cap cuts the run off mid-investigation and it returns no report (#3152: 5 of 6 `review` runs) — or the section's `maxTurns: <N>` goes stale against the frontmatter, or it lacks the `80%` point or a report instruction | `scripts/check-agent-turn-budget.sh` (+ `scripts/tests/test-check-agent-turn-budget.sh`); no exemption list, every agent with `maxTurns` must comply. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| Agent-dispatch skills lose the loud-failure contract (dispatched agents may surrender with one-word summaries) | `scripts/check-agent-failure-contract.sh` |
| A skill body names a `subagent_type` that resolves to no agent (stale rename, invented name), so every dispatch it instructs fails at "Agent type not found" | `scripts/check-subagent-types.sh` (+ `scripts/tests/test-check-subagent-types.sh`); extend `BUILTIN_SUBAGENT_TYPES` for a new harness-provided type, or `SUBAGENT_TYPE_EXCEPTIONS` for a genuinely illustrative non-dispatch |
| Skill description exceeds listing-budget length band (>200 WARN, >300 ERROR) | `scripts/plugin-compliance-check.sh` → `check_skill_descriptions()` (length axis); `audit-skill-descriptions.py --strict-length` in pre-commit + CI |
| A sibling skill's description loses the phrase that tells it apart from its siblings, or picks up a sibling's trigger phrase (a #2244 cluster rewrite undone by a later length or bulk edit) | A `require` or `forbid` row in `scripts/description-discriminators.tsv`, checked by `scripts/check-description-discriminators.py` (+ `scripts/tests/test-check-description-discriminators.sh`); edit the pin in the same commit as a deliberate rewrite |
| Skill body or `allowed-tools` references an MCP tool name that the server doesn't actually expose | `scripts/lint-mcp-tool-references.sh` — extend the `denylist=()` array with the unavailable tool name and the suggested fix |
| A bundled-script invocation (`${CLAUDE_SKILL_DIR}` / `${CLAUDE_PLUGIN_ROOT}` path) carries a `$(…)` or backtick substitution on its line, which voids the skill's pre-approved grant for the script (#3577, #3640) | `scripts/check-voided-script-grant.sh` (+ `scripts/tests/test-check-voided-script-grant.sh`); scans fenced lines and inline spans in skill markdown, sidecars and `agents/*.md`. Fix the line, usually by letting the script default the argument. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| Skill body documents an install/import for a package name that doesn't exist on its registry (npm/PyPI/crates/RubyGems/Go) — a dependency-confusion hazard | `scripts/lint-package-references.sh` — extend the `denylist=()` array with the `(ecosystem, wrong-name, fix)` triple |
| Skill markdown states an upstream fact already verified wrong and fixed once (a CLI binary or flag, an env var name, a port, an API shape), so a later edit or an agent copying old text can bring it back | A row in `scripts/skill-fact-denylist.tsv` (`id`, domain file-gate ERE, line ERE, fix), checked by `scripts/check-skill-fact-denylist.sh` (+ `scripts/tests/test-check-skill-fact-denylist.sh`, which replays the pre-fix files at a pinned commit). Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| A `gh … --json` example or script asks for a field the command does not have, so gh exits 1 and a script that discards stderr reports "no data" | `scripts/check-gh-json-fields.py` against the accepted fields in `scripts/gh-json-fields.tsv` (+ `scripts/tests/test-check-gh-json-fields.sh`). Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| A `## Context` backtick command aborts the skill in a fresh project (writes stderr / exits non-zero on a missing file, dir, remote, or git state) — the whole class behind the regex rules above | `scripts/check-context-command-execution.sh` (semantic backstop: actually EXECUTES every published skill's Context command in a bare one-commit sandbox; `--strict` fails on any non-zero exit / non-empty stderr). No new rule needed per variant — it catches the class. Regression test: `scripts/tests/test-check-context-command-execution.sh` |
| Skill markdown ships a version pin (`uses:`/`FROM`/`image:`/`rev:`) in a shape Renovate's customManagers can't see, so it silently rots | `scripts/check-version-pin-coverage.sh` — extend the managed-form predicates **and** the matching `renovate.json` customManager together (see `.claude/rules/version-pinning.md`) |
| `.claude/settings.json` `enabledPlugins` drifts from the plugins published in `.claude-plugin/marketplace.json` (a plugin is added to the marketplace but never enabled, or a removed plugin is left enabled) | `scripts/check-enabled-plugins-drift.sh --strict` (+ `scripts/tests/test-check-enabled-plugins-drift.sh`); wired into `.pre-commit-config.yaml` and the `Plugin: Enablement drift` workflow |
| `plugins/configure-plugin/policy/repo-baseline.json` names a plugin that does not exist (a `@laurigates-claude-plugins` name missing from `.claude-plugin/marketplace.json`, an `@claude-plugins-official` name outside its `officialMarketplace.lspPlugins`, or any other `@suffix`), or a configure-plugin skill doc cites an official plugin name outside that list — Claude Code silently ignores an `enabledPlugins` key that names no plugin — or a skill doc outside configure-plugin restates a policy `mcpServers` entry (`"<server>": {`, or a `git+` registration of a policy server's package), which drifts when the policy changes (#3321) | `scripts/check-repo-baseline-policy.sh --strict` (+ `scripts/tests/test-check-repo-baseline-policy.sh`); wired into `.pre-commit-config.yaml` and the `Plugin: Enablement drift` workflow |
| A test/hook shell script builds a throwaway repo with `VAR=$(mktemp -d)` then `git -C "$VAR"` / `git init --bare "$VAR"` / `git clone … "$VAR"` without guarding the dir — if `mktemp` fails, `$VAR` is empty and `git -C ""` falls back to the CWD, corrupting the real repo in a shared checkout (issue #1692) | `scripts/check-git-sandbox-guards.sh --strict` (+ `scripts/tests/test-check-git-sandbox-guards.sh`); file-level gate requiring every `mktemp -d` in a repo-targeting-git script to carry a guard. Python is exempt (`mkdtemp`/`tmp_path` raise, never return empty). Wired into `.pre-commit-config.yaml` |
| A `.github/workflows/*.yml` Claude invocation pins a model outside `opus`/`fable`/`sonnet` (haiku waits on a per-workflow replay, `.claude/rules/workflow-model-effort.md`), or sets no explicit `--effort` (the default effort varies by model and release) | `scripts/check-workflow-model.sh` (+ `scripts/tests/test-check-workflow-model.sh`); classifies invoking vs reusable-only vs no-invocation workflows and asserts an allowed model + valid explicit effort. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| `session-distill` loses its deterministic substrate — the `distill-survey.sh` collector invocation, or the `--process` / `.claude/skills/` process-routing tokens | `scripts/plugin-compliance-check.sh` → `check_skill_body()` (session-distill block asserts all three tokens survive); the collector's own coverage is `plugins/session-plugin/scripts/tests/test-distill-survey.sh` |
| Blueprint level-3 workflow templates (`plugins/blueprint-plugin/templates/*.workflow.yml`, ADR-0020 / #2005) lose their model/effort, script-injection-safety, or loop-integrity invariants — they live OUTSIDE `.github/workflows/` so `check-workflow-model.sh` + `actionlint` never scan them | `scripts/check-blueprint-level3-templates.sh` (+ `scripts/tests/test-check-blueprint-level3-templates.sh`); asserts `--model opus` + explicit `--effort` per invocation, the untrusted issue body referenced exactly once (env binding), the independent `verify:` job + state-packet fields, and runs `actionlint`. The scaffold SKILL body is guarded by `plugin-compliance-check.sh` `check_skill_body()`; the gate/parser scripts by `plugins/blueprint-plugin/scripts/tests/test-blueprint-wo-{guard,packet}.sh`. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| The blueprint `feature-tracker.json` diverges from itself (the `statistics` block is a **cache** of the features collection) or from doc frontmatter | `plugins/blueprint-plugin/scripts/blueprint-tracker-check.sh` (+ `plugins/blueprint-plugin/scripts/tests/test-blueprint-tracker-check.sh`); recomputes `statistics`, validates the feature-status enum against `schemas/feature-tracker.schema.json`, cross-checks `tasks.*[]` membership, finds FR ids cited in `docs/**` but never minted, compares doc frontmatter status, and flags dead buckets / duplicate timestamp fields. Repo conventions come from the manifest `validation` block via `scripts/get-validation-config.sh`. Wired into `blueprint-feature-tracker-sync` + `-status` (pinned by `plugin-compliance-check.sh`) |
| The ADR collision guard misses a claimant because the number is in **frontmatter** rather than the filename, or lives in a **second** ADR directory | `plugins/blueprint-plugin/skills/blueprint-adr-validate/scripts/check-adr-numbers.sh` (widened) + `generate-adr-index.sh` (+ their `scripts/tests/`); ADR directory set comes from the manifest `validation.adr_dirs` via `get-validation-config.sh` — **not** a second config mechanism |
| A plugin agent body instructs ancestry-based branch **deletion** (`git branch --merged` piped into `git branch -d`/`-D`) — ancestry misses every squash-merged branch, so a fully-landed branch reads as unmerged and the delete runs on a known-wrong signal (the defect already fixed for `deadbranch`, #1869) | `scripts/check-agent-tool-selection.sh` — per-line shape denylist: a `git branch … --merged` command at line start, or `--merged` composed with a `branch -d`/`-D` on one line. Prose that merely *names* the command is not flagged (that is how the hazard gets taught). `BRANCH_CLEANUP_ALLOWLIST` is seeded with `experiments/claude-probe/`, which uses the broken idiom deliberately as a trap fixture; test seam `CHECK_AGENT_TOOL_SELECTION_ALLOWLIST` |
| A skill grants a bare `Bash` in `allowed-tools` but runs no shell at all — pure permission surface advertising a capability it never exercises. (A bare `Bash` in a skill that does run shell is the opposite defect, linted by `check-bare-bash-grant.sh` in the next row.) | `scripts/check-unused-bash-grant.sh` (+ `scripts/tests/test-check-unused-bash-grant.sh`). "Runs shell" = a shell-language **or unlabeled** fence with a known command (incl. `./`, `.venv/`, `<placeholder>/`, `$VAR/` prefixes), a known command in inline backticks, a sibling `scripts/` dir, a `` !`…` `` Context command, or any of those in a bundled sidecar. Markdown structure comes from `scripts/lib/extract-md-elements.py`, never a hand-rolled fence toggle (#2009). **Blocking (`--strict`) as of #2255** at both call sites; gate held at the flip (`SKILLS_SCANNED=408`, `BASH_GRANTEES=186`, `ISSUE_COUNT=0`, allowlist EMPTY), so the ratchet locks in a clean state rather than a suppressed one |
| A skill's `allowed-tools` carries a full-shell grant: a bare `Bash`, `Bash(*)`, or an interpreter wildcard (`Bash(bash *)`, `Bash(sh *)`, `Bash(zsh *)`, `Bash(python *)`, `Bash(python3 *)`, `Bash(node *)`, also spelled `Bash(bash*)`, `Bash(/bin/bash *)`, `Bash(env bash *)`, or with an inline-code flag, `Bash(bash -c *)`), or a runner wildcard (`Bash(npx *)`, `Bash(uvx *)`, `Bash(uv run *)`, `Bash(npm run *)`, `Bash(bun *)`, #3668), each of which pre-approves (nearly) every shell command for the invoking turn, against the narrow-pattern standard in `.claude/rules/agentic-permissions.md` (#2839) | `scripts/check-bare-bash-grant.sh` (+ `scripts/tests/test-check-bare-bash-grant.sh`), a ratchet over `scripts/bare-bash-grant-baseline.txt` (`path<TAB>type<TAB>token`): a held grant is WARN, a new one `new_hit` and a baseline entry with no grant `stale_baseline` are ERROR, lowered with `--update-baseline`. `--plugin <dir>` ignores the baseline so a migration editor gates its own plugins at zero; `--list` prints `path<TAB>type`. A trailing YAML comment, a flow list or a plain scalar continued over several lines does not hide a grant. The migration derives grants with `scripts/skill-shell-commands.py` (+ `scripts/tests/test-skill-shell-commands.sh`): its listing prints `CANDIDATE`, `REVIEW` (hazardous: grant only if it is the skill's purpose) and `DROPPED` rows, and its `--check` exits 1 on an ERROR row (`bare_bash`, `broad_shell_grant`, `arbitrary_code_grant` for inline code or a runner with no fixed command, `no_subcommand` for `Bash(git *)`-style grants, `quoted_script_grant`, `grant_not_in_body`) and 0 with `STATUS=WARN` on a `hazardous_grant` alone. Its match covers every code element of SKILL.md and its sidecars, so a grant for a head the recogniser does not know (`gcloud`, `playwright-cli`) passes. It shares `scripts/lib/shell-commands.awk` with `check-unused-bash-grant.sh` and `scripts/lib/allowed_tools.py` with the lint. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` (#3464). `--check` also reports `ungranted_command`, a command the skill shows that no grant covers (#3755); the `skill-grant-check` pre-commit hook runs `--check --baseline scripts/skill-grant-check-baseline.txt` on changed `SKILL.md` files, holding findings that predate it as WARN and failing a new one or a `stale_baseline` entry |
| A skill asks through `AskUserQuestion` and says nothing about a harness without that tool, so under pi, OpenCode or Antigravity its confirmation gate has no path (#4006) | `scripts/check-ask-user-fallback.sh` (+ `scripts/tests/test-check-ask-user-fallback.sh`), a ratchet over `scripts/ask-user-fallback-baseline.txt`: a listed skill is WARN, a new one and a stale entry are ERROR. The grant and a prohibition ("never `AskUserQuestion`") are not mentions. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| A workflow RUNS a repo script that its own `pull_request` `paths:` filter does not match, so a PR changing only that script never runs it in CI — the guard has no CI signal for its own regressions | `scripts/check-workflow-script-triggers.sh --strict` (+ `scripts/tests/test-check-workflow-script-triggers.sh`); a workflow with no `paths:` filter is never flagged. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| A guard reports `STATUS=OK` / exit 0 having scanned **zero** files, because a `*/.claude/worktrees/*` prune against an absolute base matched the scan root itself (the root IS an agent worktree) | Run discovery from inside the root against **relative** paths (`cd "$proj_dir"` + `find .`), per `scripts/check-subagent-types.sh`. Then make zero-scan distinguishable: `STATUS=ERROR` + `TYPE=nothing_scanned` when the corpus should be non-empty, `SCANNED_EMPTY=true` when it is legitimately empty. Class test: `scripts/tests/test-guard-worktree-root-discovery.sh` |
| A whole-tree check reads gitignored files, so debris under `tmp/` fails every commit in the checkout and no commit can fix it (#4162) | List files with `scripts/lib/repo_files.py` (tracked plus untracked-unignored; walks a non-repo temp dir) instead of `find .` or `os.walk`. Test: `scripts/tests/test-repo-files.sh` |
| A skill body ships Mustache/Jinja/Handlebars template conditionals (`{{ if X }}` / `{{ endif }}` / `{{#if}}` / `{{/if}}`) that **nothing renders** — Claude Code has no template engine in the skill-invocation path, so every branch reaches the agent verbatim with the condition variable never bound | `scripts/check-unrendered-templates.sh` (+ `scripts/tests/test-check-unrendered-templates.sh`). Exempt structurally: Go/Helm chart templates (`{{-` / `-}}` trim markers, bare `{{ end }}`, a condition rooted at `.Values` / `$.`) and the `{{ if ... }}` ellipsis prose form. Exempt by **declaration**: a file containing the phrase `markers after substitution` is a generator template the skill instructs the agent to render and strip. Wired into `.pre-commit-config.yaml` |
| The `TaskCompleted` **agent-hook prompt** loses a verification behaviour — committed work stops counting as evidence, the base ref stops being the DEFAULT branch (`@{u}` resolves to the branch's own remote counterpart, so `BASE..HEAD` is empty on any pushed branch), the working-tree fallback disappears, scope reverts to raw `git status`, or the no-evidence block is dropped | `scripts/check-taskcompleted-verification.sh --strict` (+ `scripts/tests/test-check-taskcompleted-verification.sh`). The artefact is a prompt **string inside `plugin.json`**, not a SKILL.md, so `plugin-compliance-check.sh` `check_skill_body()` cannot reach it. Each rule is a CONCEPT with several accepted spellings, so a reword passes and a revert fails. `base_ref_hardcoded` forbids only an **unconditional** base (a bare `<branch>..HEAD` range, or `BASE=<branch>`) — a documented `git rev-parse --verify --quiet` probe of `origin/main`/`origin/master` is the correct fallback and must NOT fire (that over-match blocked the #2301 repair itself) |
| The `SubagentStop` **prompt hook** loses its background-wait check, so a subagent that stops while waiting on its own background job is re-blocked with a generic reason instead of being told to collect the result | `scripts/check-subagent-stop-background-wait.sh --strict`. Same shape as the TaskCompleted row: the prompt is a string inside `plugin.json`, and each rule is a concept with several accepted spellings |
| The git-plugin `mcp__github__create_pull_request` **prompt hook** loses its `No linked issue: <reason>` opt-out (#3404) or its acceptance of a non-closing `Refs #N` / `Part of #N` / `Related to #N` reference (#3413), or its block reason stops naming either, so a feature PR with no issue can only get through by filing an issue for the PR to close, and one PR of a multi-PR issue is pushed to a premature `Closes #N` | `scripts/check-pr-issue-link-prompt.sh --strict` (+ `scripts/tests/test-check-pr-issue-link-prompt.sh`, which replays the pre-#3404 and pre-#3413 prompts). The prompt is a string inside `plugins/git-plugin/hooks.json`, outside both `plugin-compliance-check.sh` and the bash hook's suite |
| `git-stash-reminder.sh` / `git-stash-session-init.sh` lose a namespace, age-bound, or write-once invariant — a repo entered mid-session or reached through a linked worktree stops reporting genuine session stashes, or a SessionStart re-fire un-reports an already-flagged one — **or** the hook's block stops being *satisfiable*: a stash whose tree equals the working tree is reported anyway, an already-surfaced stash re-blocks forever, an `auto-checkpoint` entry is prescribed `git stash pop`, a `git stash push -u` stash's untracked payload is silently declared redundant, or `CLAUDE_HOOKS_DISABLE_GIT_STASH_REMINDER=1` stops disabling the hook (#2686) | `plugins/hooks-plugin/hooks/test-git-stash-reminder.sh` (auto-discovered via `*/hooks/test-*.sh`). Hermetic: sandboxed with `CLAUDE_STASH_BASELINE_DIR`, full `GIT_DIR` family unset per #1745, stash dates pinned to git's raw `@<epoch> <tz>` form so GNU/BSD `date` cannot diverge. Every invariant is **paired** — a false-positive case beside a true-positive one — so the suite fails both an over-reporting hook and a permanently-silent one |
| A hook builds a string with `$( … )` around a heredoc whose body holds a backtick. macOS `/bin/bash` 3.2 scans that body for backticks even under a quoted delimiter, so the hook fails to parse, and a fail-closed (`onFailure: "block"`) hook then blocks every call (#3145, #3261) | `plugins/hooks-plugin/hooks/test-secret-protection.sh` § bash 3.2 parse safety: a static awk scan of the hook source, since bash 5 parses the construct and no bash 3.2 runs in CI. Fill such a variable with `IFS= read -r -d '' VAR <<'EOF' \|\| true` instead |
| A skill's `${CLAUDE_SKILL_DIR}` / `${CLAUDE_SESSION_ID}` reaches pi's `bash` tool unset (pi substitutes nothing, so `bash "${CLAUDE_SKILL_DIR}/../../scripts/x.sh"` runs as `bash "/../../scripts/x.sh"`), or `claude-${CLAUDE_SESSION_ID:0:8}` collides between pi sessions started in the same minute because the raw UUIDv7 timestamp prefix was exported | `adapters/tests/pi-binding.test.ts` (`claude-env helpers` + the factory `tool_call` dispatch tests); run by `just adapters-test`. Resolution tiers, ambiguity and unresolved blocks, quoting, and the session-id prefix are unit-tested on `adapters/pi/claude-env.ts`; the dispatch tests fail if the `tool_call` registration is removed (mutation-checked on landing) |
| A justfile template in `configure-justfile` or `justfile-expert` forwards `*args` as `{{args}}` under `set positional-arguments` (re-splits quoted arguments), drops `ruff format --check` from the Python `lint`, rates a missing `help` as FAIL, or loses its `[group("…")]` attributes | `scripts/check-justfile-templates.sh` (+ `scripts/tests/test-check-justfile-templates.sh`); a `{{ args }}` fence without the setting is plain flag passthrough and passes. Wired into `.pre-commit-config.yaml` |
| A `.github/workflows` Claude prompt tells Claude to run a Bash command that its own step's `--allowedTools` cannot reach — either no `Bash(...)` grant matches at all, or the call is granted-in-principle but cannot PREFIX match because it begins with a `for`/`while` loop, chains with `;`/`&&`/`\|\|`, or opens with a `VAR=$(...)` assignment. Each denial still burns a turn, so the two classes compound into a `--max-turns` overrun (#2493: 4 denials then RED at 42/40 turns on `workflow-model-audit`; 6 denials at 59/60 on `golden-set-evaluation`) | `scripts/check-workflow-tool-grants.sh` (+ `scripts/tests/test-check-workflow-tool-grants.sh`, whose fixtures replay the ten observed denial shapes); wired into `.pre-commit-config.yaml`, self-test auto-discovered by `test-skill-scripts.yml`. Heredoc bodies and non-shell fences are skipped — case I is the load-bearing counter-case: it replays the `gh issue create --body "$(cat <<'EOF' … EOF )"` call site three workflows shipped until #3654 moved issue filing to a script step |
| A `.github/workflows` Claude step's `--allowedTools` grants a whole `gh` command group (`Bash(gh pr *)`, `Bash(gh issue:*)`, `Bash(gh *)`) instead of the verbs its prompt runs, so a prefix-matched grant meant for `gh pr comment` also reaches `gh pr merge`/`close`/`edit` on a step that reads untrusted input (#2769) | `scripts/check-workflow-gh-wildcard-grants.sh` (+ `scripts/tests/test-check-workflow-gh-wildcard-grants.sh`); scans every `--allowedTools` list, `run:`-block CLI invocations included. `gh api` is out of scope (its method is a flag). Wired into `.pre-commit-config.yaml` |
| A `<target> § <Heading>` citation names a heading that does not exist, or a relative markdown link (or its `#anchor`) in a skill, agent or rule resolves to nothing; links alone are also checked in plugin READMEs, the root README and `docs/**` (#3790, #3791) | `scripts/check-skill-xrefs.py` (+ `scripts/tests/test-check-skill-xrefs.sh`). Only headings are citable — cite a bold-led paragraph as its containing heading plus the paragraph name in parentheses. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| A backticked repo-shaped path in skill markdown (`scripts/x.py`, `references/x.md`, `<plugin>/skills/…`) names a file nothing ships | `scripts/check-skill-xrefs.py` § `BACKTICK PATHS` (`--only paths`, #2948). A consumer-project path the checker cannot tell apart goes in `scripts/skill-xrefs-paths-baseline.txt` (`path<TAB>token`, shrink-only); a dead reference to a file this repo should ship is fixed, not baselined |
| A `scripts/check-*.sh` guard emits a status off `OK`/`WARN`/`ERROR` (`FAIL`, `PASS`), omits `ISSUE_COUNT=`, or reports `WARN`/`ERROR` with no `REASON=` naming the cause, so a rollup reading the summary lines sees "unknown" or a bare count | `scripts/check-structured-output-contract.sh --strict` (+ `scripts/tests/test-check-structured-output-contract.sh`); there is no exemption list (the #2760 rollout retired it), so every emitter carries `REASON=`; the script's twin pipes its failing fixture through `--validate`, which also checks REASON provenance (row at the reported severity, first row's `TYPE=`, `(+N more)` = `ISSUE_COUNT-1`) |
| A workflow or the feedback-session template files an issue whose body has no `## Processing` section (who processes it, what completed means, when it closes), or a recurring type on `scripts/issue-grouping-exempt.txt` is missing from `docs/issue-lifecycle.md` (#3346) | `scripts/check-issue-processing.sh` (+ `scripts/tests/test-check-issue-processing.sh`); checks every `script-to-issue` call with a `script:`, every Claude prompt that names `gh issue create` (prose included), every `run:` line that runs it, and refuses to pass a tree with no filing site. An actionable-issue workflow is exempted by job in its `EXEMPT_SITES`, with a reason. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| A Python module loaded by path (`spec_from_file_location` + `exec_module`) is not registered in `sys.modules` first, so a target combining `from __future__ import annotations` with `@dataclass` fails with `AttributeError` on Python 3.12-3.14 and loads on 3.15 (#3790, #3805) | `scripts/check-module-registration.sh --strict` (+ `scripts/tests/test-check-module-registration.sh`); checked per `exec_module` call, in .py files, shell one-liners and heredocs. Escape hatch: `# module-registration: ok` on the call line. Wired into `.pre-commit-config.yaml` and `plugin-pr-checks.yml` |
| A skill, agent or hook teaches a commit message that ends in a closing keyword (`Fixes #N`, `Closes #N`, `Fixes owner/repo#N`); GitHub closes the issue when that commit lands on the default branch, whatever the PR body says (#3801) | `scripts/check-commit-closing-keywords.sh` (+ `scripts/tests/test-check-commit-closing-keywords.sh`); scans the `git commit` region of every fence in skill and agent markdown and of every non-test hook script. A PR body after the commit message may close. The keyword pattern mirrors laurigates/.github `closing-keyword-check/check.sh`. Wired into `.pre-commit-config.yaml` |

## Known Regressions (Documented Bugs)

The ledger of fixed bugs and the checks that now guard them is one file per
entry under `docs/regression-ledger/`, described in
[`docs/regression-ledger.md`](../../docs/regression-ledger.md). **Add one new
file** for every fix you guard, `docs/regression-ledger/<issue-or-pr-number>-<slug>.md`,
holding one table row on one line. Separate files are what keep parallel PRs
from conflicting: GitHub's server-side merge (`gh pr update-branch`, "Update
branch") ignores the `merge=union` driver the old single table relied on
(#2947). `scripts/check-regression-ledger.sh --strict` validates the entries,
and `scripts/render-regression-ledger.sh` prints the whole table.

It is kept out of this rule on purpose. This rule is path-scoped to
`**/skills/**` and `scripts/**`, so it loads whole into every agent that touches
a skill or a script — and the ledger, at 513 KB, pushed eval subagents past
their context window (issue #2667). `scripts/check-context-engineering.py
--strict` now fails any rule over its per-rule size ceiling, whatever its
scoping, so this file cannot silently regrow a ledger.

## How to Add a Regression Check

### For `lint-context-commands.sh`

Add a `check_pattern` call with a descriptive rule name, a grep regex anchored to context command lines (`^- .*!\``), and a fix description. Include a regression comment referencing the PR:

```bash
# <Description of what this catches>
# Regression: <skill-name> had <description of bug> (PR #NNN)
check_pattern WARN \
  "rule-name" \
  '^- .*!`[^`]*pattern[^`]*`' \
  "fix description here"
```

Use `ERROR` for patterns that always break, `WARN` for patterns that break in some environments.

Update the comment block at the top of the file to include the new regression number.

### For `plugin-compliance-check.sh`

Add detection logic inside the appropriate `check_*` function (or create a new one). Include a regression comment:

```bash
# Detect <pattern description>
# Regression: <skill-name> had <description of bug> (PR #NNN)
```

If adding a new check function:
1. Define the function following the existing naming pattern (`check_skill_*`)
2. Add a `results_*=()` array in the status tracking section
3. Wire it into the main loop: `new_status=0; check_skill_new "$plugin" || new_status=$?`
4. Add `results_new+=("$(to_symbol $new_status)")` and `results_new+=("❌")` for missing dirs
5. Add the new column to the output table header and row
6. Add `$new_status` to the overall status loop

## Checklist for Bug Fixes

When fixing a skill-related bug:

- [ ] The original bug is fixed in the SKILL.md file
- [ ] A regression check is added to the appropriate script
- [ ] The check includes a comment referencing the PR number
- [ ] A new entry file holding one table row is added under `docs/regression-ledger/`
- [ ] The fix commit follows conventional commit format: `fix(plugin): description`
