#!/usr/bin/env python3
"""Parse Claude Code session transcripts into normalized friction events.

Reads JSONL files under ~/.claude/projects/*/ (or paths given on argv) and emits
one friction event per line on stdout (or to --out). A friction event looks like:

    {"session": "...", "ts": "...", "kind": "hook_block", "signature": "...",
     "tool": "Bash", "evidence": "first EVIDENCE_MAX_CHARS of the offending content"}

A hook_block whose harness wrapper names the plugin cache path also carries
"plugin" and "version" (the build that ran; see build_stamp, #3220).

Kinds:
  hook_block         PreToolUse exit-2 or explicit "blocked by a hook" in content
  tool_error         tool_use_result with is_error: true that is not a hook block
  classifier_denial  is_error opening with the auto-mode classifier's denial prose,
                     keyed classifier:<reason> (needle table, `other` fallback)
  user_reject        is_error with content matching "user (doesn't|does not) want"
  user_interrupt     user message starts with "[Request interrupted"
  plan_mode          assistant tool_use name == "ExitPlanMode"
  push_to_pr_branch  git push result mentioning an existing open PR / protected branch
  stop_hook_feedback isMeta user record "Stop hook feedback:\\n<reason>", keyed stop:<hook>
  hook_feedback      any other isMeta "<Event> hook feedback|error:" record (unkeyed)

Run with --list-prefixes to count every "<Event> hook feedback|error:" prefix
seen in isMeta records and which branch handles it (the #2659 class sweep).
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Iterator

HOME = Path(os.path.expanduser("~"))
DEFAULT_ROOT = HOME / ".claude" / "projects"

# How much of an event's content survives into `evidence`.
#
# This is a MEASUREMENT budget, not a display budget: the marker that
# distinguishes one hook-message variant from another routinely sits in the
# message TAIL, past the harness's own
# "PreToolUse:Bash hook error: [bash <abs-path>/<hook>.sh]: " wrapper (~85-150
# chars before the hook's first word). At the former 400 the post-#2148
# head/tail block message was cut mid-way through "This fires only when the
# read is the WHOLE command", so a reader classifying events off parser output
# could not tell the current message from its pre-#2148 ancestor. In the W33
# window that manufactured 12 phantom "legacy" hook blocks out of 27 (a naive
# read gave 15 post-fix / 12 legacy; recovering the same events from the raw
# transcripts corrected it to 27 / 0).
EVIDENCE_MAX_CHARS = 1200
GITLEAKS_TIMEOUT_S = 120

# A hook block is identified by the harness's own wrapper prose, never by a
# bare "exit code 2": that phrase appears verbatim in ordinary tool output
# (e.g. `ugrep: ... exit code 2` on a missing file), so matching it anywhere
# misclassified unrelated tool errors as hook blocks (27% of W32 hook_block
# events were not hook blocks at all).
HOOK_BLOCK_RE = re.compile(
    r"(blocked by (?:a |the )?hook|PreToolUse[^\n]*hook error|PreToolUse.*blocked)",
    re.I,
)
USER_REJECT_RE = re.compile(
    r"user (?:doesn'?t|does not|did not|refused to|declined)", re.I
)
PUSH_PR_RE = re.compile(
    r"(open pull request|protected branch|pr .*already open|has an open PR|refusing to push)",
    re.I,
)
INTERRUPT_RE = re.compile(r"^\[Request interrupted")

# An auto-mode classifier denial reaches the transcript as an is_error
# tool_result that opens with the harness's own prose (toolUseResult carries
# the same text behind "Error: "). Anchored at the start, so a failing command
# whose OUTPUT quotes a denial (a grep over transcripts) stays a tool_error.
CLASSIFIER_DENIAL_RE = re.compile(
    r"^\W*(?:Error:\s*)?Permission for this action (?:was|has been) denied by "
    r"the Claude Code auto[- ]mode classifier",
    re.I,
)
# The reason clause: "Reason: [<category>]." in the observed format, or free
# text up to the sentence end if the brackets are ever dropped.
CLASSIFIER_REASON_RE = re.compile(r"\bReason:\s*(?:\[([^\]\n]+)\]|([^\n.]+))")
# Reason needles -> fixed slugs (#3365, decision A), the shape the
# worktree-isolation variants use: the reason taxonomy is server-side and not
# documented as stable, so a fixed table keeps signatures comparable week to
# week, and a reason no needle matches lands in `classifier:other` instead of
# minting a new slug. Every needle is a reason seen in real transcripts. When
# `classifier:other` passes 20% of classifier events, read its evidence and add
# a needle. Matched lowercase against the reason clause only.
CLASSIFIER_REASON_NEEDLES = (
    ("undermining oversight", "undermining-oversight"),
    ("destructive or unwanted", "destructive-or-unwanted"),
    ("unauthorized access", "unauthorized-access"),
)
# Evidence can end up in public issues, so secrets are cut before it leaves the
# parser (#4284). gitleaks finds them when it is installed (redact_events); these
# patterns are the second layer, and the only one without it. Known prefixes
# match at any plausible length: an AWS key id is 20 characters, and a token cut
# off by a log line is shorter than gitleaks expects. What has no known prefix is
# cut by length alone: over 40 characters, or from 32 without gitleaks, where a
# git SHA is kept.
SECRET_PREFIX_RE = re.compile(
    r"(?<![A-Za-z0-9])(?:"
    r"gh[pousr]_[A-Za-z0-9]{16,}"
    r"|github_pat_[A-Za-z0-9_]{16,}"
    r"|glpat-[A-Za-z0-9_\-]{16,}"
    r"|sk-[A-Za-z0-9_\-]{16,}"
    r"|xox[abeoprs]-[A-Za-z0-9\-]{10,}"
    r"|(?:AKIA|ASIA)[A-Z0-9]{16}"
    r"|AIza[A-Za-z0-9_\-]{16,}"
    r"|hf_[A-Za-z0-9]{16,}"
    r"|npm_[A-Za-z0-9]{16,}"
    r")"
)
SECRET_RE = re.compile(r"[A-Za-z0-9_\-]{32,}")
GIT_SHA_RE = re.compile(r"[0-9a-f]{40}")

# Hook output that is NOT a PreToolUse block reaches the transcript as a meta
# user record rather than a tool_result: `isMeta: true`, string content
# "Stop hook feedback:\n<reason>". Nothing above ever saw it, so Stop-hook
# friction was invisible to the weekly report (#2659). Anchored at the start of
# the record so a skill body that merely quotes the phrase is not a hook record.
META_HOOK_RE = re.compile(r"^([A-Za-z]+) hook (feedback|error):\n?")
# A prompt-type hook renders its feedback as "[<prompt>]: <reason>".
PROMPT_HOOK_RE = re.compile(r"^\[(.*?)\]: ", re.S)

# Stop-hook reasons never name their script, so each hook is keyed on prose it
# ships. Every needle is text the deployed hook emits; the fixture that proves
# it is generated from the hook sources (tests/fixtures/stop_hook_feedback).
STOP_HOOK_NEEDLES = (
    ("git stash(es) created during this session", "git-stash-reminder"),
    ("TODO/FIXME/HACK/XXX marker(s)", "task-completeness"),
    ("Unresolved merge conflict markers found in", "task-completeness"),
    ("debugging artifact(s) (console.log", "task-completeness"),
    ("Avoid quoting AI work in calendar time", "no-calendar-estimates"),
    ("That names a measured rate", "no-calendar-estimates"),
    ("session-plugin:session-end orchestrator", "session-end-nudge"),
)
# Prompt-type Stop/SubagentStop hooks, keyed on the prompt's opening sentence.
STOP_PROMPT_NEEDLES = (
    (
        "You are evaluating whether a subagent's output is complete and actionable",
        "subagent-output-check",
    ),
)
STASH_ENTRY_RE = re.compile(r"^\s+stash@\{\d+\}", re.M)

# Build stamp of a hook block (#3220). When the harness names the hook command
# in its wrapper ("PreToolUse:Bash hook error: [bash <home>/.claude/plugins/
# cache/<marketplace>/<plugin>/<version>/hooks/<name>.sh]: ..."), the install
# path carries the plugin and the version that actually ran. Project-scope
# installs pinned below the user-scope version keep running the old build, so a
# fix can look ineffective when it was never deployed; the weekly report's
# build-share row is computed from these two fields. A wrapper that names no
# cache path ("[command hook 6]", an unexpanded ${CLAUDE_PLUGIN_ROOT}) is
# stamped only by a version marker in the message (VERSION_MARKER_RE, #3532);
# without one the event carries neither field.
#
# The path is read from the wrapper bracket only, never from the message after
# it: a hook message can quote a cache path (a blocked `cat .../hooks/a.sh`),
# and that version did not run the hook. HOOK_WRAPPER_RE captures the first
# "[...]" after "hook error:" / "hook blocking error ...:" on the same line.
# Some blocks carry no bracket ("hook error: WORKTREE LOCATION: ...");
# HOOK_ERROR_RE finds where their message starts.
HOOK_ERROR_RE = re.compile(r"\bhook (?:blocking )?error\b[^\n\[]*?:")
HOOK_WRAPPER_RE = re.compile(HOOK_ERROR_RE.pattern + r"[ \t]*\[([^\]\n]*)\]")
BUILD_STAMP_RE = re.compile(
    r"plugins[/\\]cache[/\\][^/\\\s\]]+[/\\]([^/\\\s\]]+)[/\\]([^/\\\s\]]+)"
    r"[/\\]hooks[/\\]"
)
# Version marker a blocking hook appends to its own message (#3532,
# hooks/lib/hook-block.sh): "[<plugin>@<version>]" read from the plugin's
# plugin.json. It is the stamp when the wrapper names no path. The helper prints
# it as the last line of the message, so only a line that is nothing but a
# marker counts, and the last such line wins: one quoted earlier (an echoed
# command) did not run. "@unknown" is that hook's marker too, and gives no stamp.
VERSION_MARKER_RE = re.compile(
    r"^\[([a-z0-9][a-z0-9._-]*-plugin)@"
    r"(\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?|unknown)\][ \t]*$",
    re.M,
)

EDIT_VERB_RE = re.compile(
    r"\b(add|addition|fix|change|remove|delete|drop|rename|refactor|"
    r"implement|write|create|build|update|migrate|modify|patch|"
    r"replace|rewrite|port|upgrade|downgrade|install|configure|"
    r"set\s+up|hook\s+up|wire\s+up)\b",
    re.I,
)
QA_PREFIX_RE = re.compile(
    r"^\s*(?:how|what|why|does|do|did|can|could|is|are|was|were|"
    r"should|shall|when|where|which|who|whom|whose)\b",
    re.I,
)
QA_CONTAINS_RE = re.compile(
    r"\b(explain|describe|tell me about|clarify|walk me through)\b",
    re.I,
)


def redact(text: str, strict: bool = True) -> str:
    """Strip $HOME paths and token-looking strings.

    ``strict`` is for evidence gitleaks has not scanned: it cuts from 32
    characters instead of from 41, which also shortens long test names.
    """
    if not text:
        return text
    text = text.replace(str(HOME), "$HOME")
    text = SECRET_PREFIX_RE.sub(lambda m: m.group(0)[:6] + "…", text)

    def cut(m: re.Match[str]) -> str:
        run = m.group(0)
        if GIT_SHA_RE.fullmatch(run) or (not strict and len(run) <= 40):
            return run
        return run[:6] + "…"

    return SECRET_RE.sub(cut, text)


def gitleaks_secrets(text: str) -> list[str] | None:
    """The secrets gitleaks finds in ``text``, longest first.

    None when it is not installed or fails, which is not the same as finding
    nothing: the caller then redacts strictly.
    """
    exe = shutil.which("gitleaks")
    if exe is None:
        return None
    try:
        proc = subprocess.run(
            [
                exe,
                "stdin",
                "--no-banner",
                "--ignore-gitleaks-allow",
                # A decoded secret is not in the text, so it could not be cut.
                "--max-decode-depth=0",
                "--exit-code=0",
                "--report-format=json",
                "--report-path=-",
            ],
            input=text,
            capture_output=True,
            encoding="utf-8",
            errors="replace",
            timeout=GITLEAKS_TIMEOUT_S,
            check=True,
        )
        found = {f["Secret"] for f in json.loads(proc.stdout or "[]") or []}
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
        return None
    return sorted((x for x in found if x), key=len, reverse=True)


def redact_events(events: list[dict]) -> str:
    """Redact, then truncate, every event's evidence in place.

    One gitleaks run covers all events. Truncation comes last: a token cut at
    the evidence limit can be too short to recognise. Returns the redactor used.
    """
    secrets = gitleaks_secrets("\n\n".join(ev["evidence"] for ev in events))
    for ev in events:
        text = ev["evidence"]
        for secret in secrets or ():
            text = text.replace(secret, secret[: min(6, len(secret) // 4)] + "…")
        ev["evidence"] = redact(text, strict=secrets is None)[:EVIDENCE_MAX_CHARS]
    return "patterns" if secrets is None else "gitleaks"


def first_text(content) -> str:
    """Extract first text content from a message.content (string or list)."""
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        for item in content:
            if isinstance(item, dict):
                if item.get("type") == "text" and "text" in item:
                    return item["text"]
                if item.get("type") == "tool_result":
                    inner = item.get("content")
                    if isinstance(inner, str):
                        return inner
                    if isinstance(inner, list):
                        for sub in inner:
                            if isinstance(sub, dict) and sub.get("type") == "text":
                                return sub.get("text", "")
    return ""


# Since Claude Code 2.1.317 the harness wraps plugin hook output as
# "[command hook N]" instead of "[bash .../bash-antipatterns.sh]", so the
# script name no longer appears in the evidence. These lowercased needles are
# prose only the bash-antipatterns / bash-safety hooks emit; an unstamped block
# carrying one of them is attributed to those hooks (2026-W46: 175 of 303
# blocks fell to `hook:unclassified` without this).
_UNSTAMPED_BA_NEEDLES = (
    "blocked: 'cat",
    "blocked: 'head",
    "blocked: 'tail",
    "chaining git commands",
    "instead of 'sed -i'",
    "the 'sed -i' operand",
    "taskoutput tool",
    "avoid broad staging commands",
    "'timeout' command is usually unnecessary",
    "instead of 'awk'",
    "piping network content directly to a shell",
    "parsing test output with grep chains",
    "use heredoc directly in git commit",
    "use the write tool instead of",
)


# Leading message text of the other blocking hooks, lowercased, so they too
# classify without the script name the "[command hook N]" wrapper dropped
# (#3532; 2026-W47: 33 of 356 hook blocks still `hook:unclassified`). The text
# also works for worktree-location-guard's bracketless
# "PreToolUse:Bash hook error: WORKTREE LOCATION: ..." shape. Each needle must
# occur in its hook's source; test_friction_parse.py checks that.
_HOOK_MESSAGE_KEYS = (
    ("blocked: command accesses a sensitive file", "hook:secret-protection"),
    (
        "blocked: command may expose secret environment variables",
        "hook:secret-protection",
    ),
    (
        "blocked: dumping the full environment may expose secrets",
        "hook:secret-protection",
    ),
    ("blocked: access to .env file", "hook:secret-protection"),
    ("blocked: access to ssh key/config", "hook:secret-protection"),
    ("blocked: access to cloud credentials", "hook:secret-protection"),
    ("blocked: access to credential file", "hook:secret-protection"),
    ("blocked: access to private key file", "hook:secret-protection"),
    ("worktree location:", "hook:worktree-location-guard"),
    ("pr issue linking:", "hook:pr-issue-linking"),
    ("refusing this graphql", "hook:external-pr-merge-guard"),
    ("refusing this command:", "hook:external-pr-merge-guard"),
    ("terraform safety:", "hook:terraform-apply"),
    ("terraform state lock:", "hook:terraform-state-lock"),
    ("kubectl safety:", "hook:kube-context"),
    ("helm safety:", "hook:kube-context"),
    ("skaffold safety:", "hook:kube-context"),
)


def classifier_reason_slug(evidence: str) -> str:
    """Slug of a classifier denial's reason, `other` when no needle matches.

    Only the reason clause is searched, so needle text elsewhere in the
    message cannot key the event; a denial with no reason clause is `other`.
    """
    m = CLASSIFIER_REASON_RE.search(evidence or "")
    if not m:
        return "other"
    reason = (m.group(1) or m.group(2) or "").lower()
    for needle, slug in CLASSIFIER_REASON_NEEDLES:
        if needle in reason:
            return slug
    return "other"


def canonical_signature(kind: str, tool: str, evidence: str) -> str:
    """Collapse similar-looking evidence into a stable cluster key."""
    ev = evidence.lower()
    if kind == "hook_block":
        # Sub-classify bash-antipatterns hook output. Match both the new
        # BLOCKED: substitution-format messages introduced in PR #1378 and
        # the older REMINDER: prose form for the same patterns, so the
        # signature is stable across the format transition. The hook
        # script name appears in the transcript record because the
        # harness wraps the message as
        # "PreToolUse:Bash hook error: [bash .../bash-antipatterns.sh]: ...".
        # Substring matches are intentionally narrow (the exact prose the
        # hook emits) to avoid false positives from incidental "blocked"
        # phrasing in unrelated content.
        #
        # #2788 split the safety blocks (broad git staging, network-to-shell
        # pipes, git chains, ...) into bash-safety.sh. They keep their
        # `hook:bash-antipatterns:*` signatures so weekly trends stay
        # comparable across the split; without this, those blocks fell to
        # `hook:unclassified`.
        if (
            "bash-antipatterns" in ev
            or "bash-safety" in ev
            or ("[command hook" in ev and any(n in ev for n in _UNSTAMPED_BA_NEEDLES))
        ):
            if "blocked: 'grep" in ev or "blocked: 'rg" in ev:
                return "hook:bash-antipatterns:grep-rg"
            if "blocked: 'find" in ev:
                return "hook:bash-antipatterns:find"
            if (
                "blocked: 'cat" in ev
                or "blocked: 'head" in ev
                or "blocked: 'tail" in ev
            ):
                return "hook:bash-antipatterns:cat-head-tail"
            # git && chaining still uses REMINDER: prose, not BLOCKED:.
            if "chaining git commands" in ev:
                return "hook:bash-antipatterns:git-chain"
            # Forward-compatible: future substitution-format upgrades
            # (W22 watch-list candidates — see ~/.claude/rules/friction/
            # 2026-W22-frictions.md "Other watch-list patterns").
            if "ls" in ev and (
                "glob tool for pattern-based file listing" in ev or "blocked: 'ls" in ev
            ):
                return "hook:bash-antipatterns:ls-glob"
            if "this command has " in ev and " pipes" in ev:
                return "hook:bash-antipatterns:long-pipeline"
            if "taskoutput tool" in ev:
                return "hook:bash-antipatterns:taskoutput"
            # REMINDER-format detectors. Every check above keys on the
            # BLOCKED: substitution format or on prose unique to one older
            # detector, so this table is appended rather than interleaved:
            # an event that already matched above still matches above, and
            # the ONLY events this table can capture are ones that used to
            # fall through to `:other`. That containment is structural, and
            # it is what the dual-parser identical-input check asserts.
            #
            # Why split at all (2026-W35): merged, `:other` was 74 events /
            # 45 sessions / 42.9% prevalence / 42.2% same-session repeat --
            # the second-largest cluster in the corpus and up from 46 ev /
            # 27.2% in W34. Dissolved, no detector exceeds 15.2% repeat
            # except `awk` (50.0%, but n=2 sessions). The 42.2% was an
            # aggregation artifact, so citing it as a teaching-failure
            # signal for any single detector would have been wrong -- and
            # while the eight shared one key, no per-detector escalation
            # gate could be written at all. See issue #2420.
            #
            # ORDERING. Each needle carries the detector's own quoted token
            # rather than the shared lead-in, because detectors share a
            # phrase and a loose test placed first swallows its neighbour
            # silently (the shape PR #2421 hit):
            #   * "use the edit tool instead of"  -> 'sed -i' AND 'awk'
            #   * "use the write tool instead of" -> 'cat > file' (the
            #     cat-write detector, which is NOT in this table and must
            #     keep falling through to `:other`)
            # echo/printf > file has no needle: since #3175 it is a
            # non-blocking additionalContext nudge, never a block message.
            # test_friction_parse.py pins both the split and the ordering.
            for needle, detector in (
                # Quoted-token needles first: the narrowest tests, and the
                # ones whose shared lead-in would otherwise cross-match.
                ("instead of 'sed -i'", "sed-inplace"),
                # Not REMINDER-format: the sed block that names an operand it
                # could not resolve, and the hook's own awk crash under a
                # non-UTF-8 locale (#3313). Neither contains an earlier needle.
                ("the 'sed -i' operand", "sed-unresolved"),
                ("awk: towc: multibyte conversion failure", "awk-multibyte-crash"),
                ("instead of 'awk'", "awk-edit"),
                # Unshared prose; order among these is not load-bearing.
                ("'timeout' command is usually unnecessary", "timeout"),
                ("avoid broad staging commands", "git-add-broad"),
                ("use heredoc directly in git commit", "commit-heredoc"),
                ("parsing test output with grep chains", "test-grep-chain"),
                ("piping network content directly to a shell", "net-pipe-shell"),
            ):
                if needle in ev:
                    return f"hook:bash-antipatterns:{detector}"
            return "hook:bash-antipatterns:other"
        # Other hook scripts produce identifiable script-name substrings
        # via the same "[bash .../<name>.sh]" wrapper. Match those first
        # so the legacy needle table doesn't false-positive on hook prose
        # that mentions a sibling concept (e.g. a branch-protection
        # message that references "pr metadata" in passing).
        # The Claude Code binary's own Edit/Write worktree guard. It arrives as
        # "PreToolUse:<Edit|Write> hook error:" with no [bash …] or
        # [command hook N] wrapper, so no hook needle matches it (2026-W48:
        # 20 of 48 hook:unclassified). base-repo = a path outside the session
        # worktree's repo (13/13 in W48 were nested checkouts under
        # ~/repos/<org>/, #2371's shape); other-worktree = a sibling worktree.
        if "this session is running in an isolated git worktree" in ev:
            if "base repo checkout" in ev:
                return "hook:harness-worktree-guard:base-repo"
            if "different worktree" in ev:
                return "hook:harness-worktree-guard:other-worktree"
            return "hook:harness-worktree-guard:other"
        if "secret-protection" in ev:
            return "hook:secret-protection"
        for needle, sig in _HOOK_MESSAGE_KEYS:
            if needle in ev:
                return sig
        for needle, sig in [
            # git-plugin's merge-method guard: its reason text can say
            # "independent conventional commits", so it must precede the
            # conventional-commit needle (2026-W49: 1 of 3 misfiled there).
            ("merge method:", "hook:merge-method"),
            ("branch-protection", "hook:branch-protection"),
            ("pr metadata", "hook:pr-metadata"),
            ("conventional commit", "hook:conventional-commit"),
            ("gitleaks", "hook:gitleaks"),
            ("pre-commit", "hook:pre-commit"),
            ("refusing to merge", "hook:external-pr-merge-guard"),
        ]:
            if needle in ev:
                return sig
        return "hook:unclassified"
    if kind == "classifier_denial":
        return f"classifier:{classifier_reason_slug(evidence)}"
    if kind == "push_to_pr_branch":
        return "push:branch-has-open-pr"
    if kind == "plan_mode":
        return "plan:entered-plan-mode"
    if kind == "plan_mode_legitimate":
        return "plan:legitimate-change-request"
    if kind == "user_reject":
        return f"reject:{tool.lower()}"
    if kind == "user_interrupt":
        return "interrupt:user"
    if kind == "tool_error":
        # The Claude Code harness's own worktree-isolation guard, split out
        # ahead of the generic error:<tool> fallback. It is emitted by the
        # binary (verified present in 2.1.231-2.1.233), not by any hook here,
        # so it never carries the PreToolUse wrapper HOOK_BLOCK_RE keys on and
        # lands in tool_error. In the W34 window it was 176 events: 52.0% of
        # the error:bash bucket and 31.8% of ALL friction, which made
        # error:bash appear to escalate on both of W33's pre-registered axes
        # (85.1% prevalence / 64.9% repeat) while the residual was flat
        # (64.9% / 52.7% vs W33's 65.6% / 52.5%). Left merged, it hides every
        # other cause in the bucket.
        # See ~/.claude/friction-reports/2026-W34-frictions.md (§Signal A,
        # §Signal E, PR-READY 2).
        #
        # The signature stays tool-keyed rather than hardcoding `bash`: the
        # guard also fires on Monitor's shell argument (9 of the 176), and
        # flattening those into an error:bash:* key would misattribute them.
        #
        # The variants are separated because they have DIFFERENT OWNERS, and
        # the sub-counts are the whole reason to split: only the first class is
        # an upstream false positive.
        if "isolated in the worktree" in ev:
            # Order matters: the worktree-gone message also says "shared
            # checkout" (naming the parent as the recovery target), so it has
            # to be tested before the cross-repo needle.
            if "no longer exists" in ev:
                # The worktree was removed while its agent was still live.
                # Owner: worktree-cleanup gating (.claude/rules/
                # agent-coworker-detection.md "never force-remove worktrees
                # you don't own").
                variant = "worktree-gone"
            elif "shared checkout" in ev:
                # The command demonstrably targeted another checkout -- `cd`
                # into a sibling repo, `git -C <parent>`, or a cwd that had
                # already escaped. Owner: agent dispatch/briefing (issue
                # #2371's shape).
                variant = "cross-repo"
            elif "verify" in ev or "verified" in ev:
                # The harness could not PROVE the command stays inside the
                # worktree, so it refused a command that was usually fine:
                # "too complex to verify" (128), plus the eval / COMPLETE /
                # env / xargs-stdin phrasings (5). 71.0% of these contain no
                # `git` at all and 84.7% no git write, so shell complexity is
                # standing in for git targeting. Owner: upstream Claude Code.
                variant = "unverifiable"
            else:
                # Forward-compatible: a phrasing this table does not know
                # stays visible instead of being absorbed into a sibling
                # variant, mirroring hook:bash-antipatterns:other above.
                variant = "other"
            return f"error:{tool.lower()}:worktree-isolation:{variant}"
        # "not found" is anchored to the shell/PATH forms only. A bare
        # \bnot found\b matched any payload that merely reported something
        # absent (kubectl `pods "x" not found`, Blender `enum "X" not found`),
        # so 27 of 28 W32 `error:bash:not-found` events were false positives.
        m = re.search(
            r"(\bENOENT\b|\bEACCES\b|command not found|: not found"
            r"|\bpermission denied\b|\btimeout\b|\bconnection refused\b)",
            ev,
            re.I,
        )
        if m:
            token = m.group(1).lower().lstrip(": ")
            # Both shell forms collapse to the historical `not-found` token so
            # the signature stays comparable across weeks.
            if "not found" in token:
                token = "not found"
            return f"error:{tool.lower()}:{token.replace(' ', '-')}"
        return f"error:{tool.lower()}"
    return f"{kind}:{tool.lower()}"


def build_stamp(evidence: str) -> tuple[str, str] | None:
    """(plugin, version) of the hook that produced a block, else None (#3220).

    The cache path in the harness wrapper bracket wins; a path quoted in the
    hook's own message is not a stamp. When the wrapper names no path
    ("[command hook N]") or is absent, the last "[<plugin>@<semver>]" line of
    the message is the stamp (#3532).
    """
    evidence = evidence or ""
    wrapper = HOOK_WRAPPER_RE.search(evidence)
    if wrapper:
        m = BUILD_STAMP_RE.search(wrapper.group(1))
        if m:
            return (m.group(1), m.group(2))
    start = wrapper or HOOK_ERROR_RE.search(evidence)
    if not start:
        return None
    markers = VERSION_MARKER_RE.findall(evidence[start.end() :])
    if not markers or markers[-1][1] == "unknown":
        return None
    return markers[-1]


def stop_hook_signature(body: str) -> str:
    """Key a Stop-hook reason on the hook that emitted it.

    git-stash-reminder is split by what the listed stashes are, because
    auto-checkpoint stashes (#2652) and deliberate ones need different fixes:
    `auto-checkpoint` when every entry is one, `mixed` when some are, `other`
    when none are. The issue's `stop:auto-checkpoint` is the first of these.
    """
    prompt = PROMPT_HOOK_RE.match(body)
    if prompt:
        for needle, hook in STOP_PROMPT_NEEDLES:
            if prompt.group(1).startswith(needle):
                return f"stop:{hook}"
        return "stop:unclassified"
    for needle, hook in STOP_HOOK_NEEDLES:
        if needle not in body:
            continue
        if hook == "git-stash-reminder":
            entries = STASH_ENTRY_RE.findall(body)
            checkpoints = [
                line
                for line in body.splitlines()
                if STASH_ENTRY_RE.match(line) and "auto-checkpoint before" in line
            ]
            if entries and len(checkpoints) == len(entries):
                variant = "auto-checkpoint"
            elif checkpoints:
                variant = "mixed"
            else:
                variant = "other"
            return f"stop:{hook}:{variant}"
        return f"stop:{hook}"
    return "stop:unclassified"


def meta_hook_record(rec: dict) -> tuple[str, str, str] | None:
    """(kind, signature, evidence) for an isMeta hook-output record, else None."""
    if rec.get("type") != "user" or not rec.get("isMeta"):
        return None
    text = first_text(rec.get("message", {}).get("content"))
    m = META_HOOK_RE.match(text or "")
    if not m:
        return None
    event, flavor = m.group(1), m.group(2)
    body = text[m.end() :]
    prompt = PROMPT_HOOK_RE.match(body)
    evidence = body[prompt.end() :] if prompt else body
    if (event, flavor) == ("Stop", "feedback"):
        return "stop_hook_feedback", stop_hook_signature(body), evidence
    # Surfaced but unkeyed: a record class nobody has classified yet must show
    # up in the report, not vanish the way Stop feedback did before #2659.
    return "hook_feedback", f"hook-{flavor}:{event.lower()}", evidence


def iter_transcripts(roots: list[Path], since: datetime | None) -> Iterator[Path]:
    for root in roots:
        if not root.exists():
            continue
        for path in sorted(root.rglob("*.jsonl")):
            try:
                mtime = datetime.fromtimestamp(path.stat().st_mtime, tz=timezone.utc)
            except OSError:
                continue
            if since and mtime < since:
                continue
            yield path


def parse_since(spec: str) -> datetime | None:
    if not spec:
        return None
    if spec.endswith("d"):
        return datetime.now(tz=timezone.utc) - timedelta(days=int(spec[:-1]))
    if spec.endswith("h"):
        return datetime.now(tz=timezone.utc) - timedelta(hours=int(spec[:-1]))
    return datetime.fromisoformat(spec.replace("Z", "+00:00"))


def iter_jsonl(path: Path) -> Iterator[dict]:
    with path.open("r", encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                yield json.loads(line)
            except json.JSONDecodeError:
                continue


def build_tool_index(path: Path) -> dict[str, str]:
    """Map tool_use_id -> tool_name from assistant records.

    In Claude Code JSONL transcripts, the tool name only lives on the
    assistant's tool_use block. The user record carrying the tool_result
    references it via tool_use_id. Without this index, every user-side
    error event would report tool "?".
    """
    index: dict[str, str] = {}
    for rec in iter_jsonl(path):
        if rec.get("type") != "assistant":
            continue
        for item in rec.get("message", {}).get("content", []) or []:
            if isinstance(item, dict) and item.get("type") == "tool_use":
                tool_id = item.get("id")
                tool_name = item.get("name")
                if tool_id and tool_name:
                    index[tool_id] = tool_name
    return index


def is_user_prompt(rec: dict) -> bool:
    """True if a user record is a genuine prompt (not a tool_result wrapper).

    isMeta records are harness-injected (hook feedback, skill bodies, caveats),
    never something the user typed; counting them let Stop-hook prose overwrite
    `last_user_prompt` and steer classify_plan_mode() (#2659).
    """
    if rec.get("type") != "user" or rec.get("isMeta"):
        return False
    content = rec.get("message", {}).get("content")
    if isinstance(content, str):
        return bool(content.strip()) and not INTERRUPT_RE.match(content)
    if isinstance(content, list):
        for item in content:
            if isinstance(item, dict) and item.get("type") == "tool_result":
                return False
        text = first_text(content)
        return bool(text.strip()) and not INTERRUPT_RE.match(text)
    return False


def classify_plan_mode(prompt_text: str) -> str:
    """Return 'plan_mode' (conceptual Q&A friction) or 'plan_mode_legitimate'.

    Only treat plan-mode entry as friction when the preceding user prompt
    looks like a question with no edit-verbs. Otherwise plan mode is a
    legitimate response to a change request.
    """
    if not prompt_text:
        return "plan_mode_legitimate"
    if EDIT_VERB_RE.search(prompt_text):
        return "plan_mode_legitimate"
    if QA_PREFIX_RE.match(prompt_text) or QA_CONTAINS_RE.search(prompt_text):
        return "plan_mode"
    return "plan_mode_legitimate"


def lookup_tool_name(rec: dict, index: dict[str, str]) -> str:
    """Resolve the tool name for a user tool_result record."""
    content = rec.get("message", {}).get("content")
    if isinstance(content, list):
        for item in content:
            if isinstance(item, dict) and item.get("type") == "tool_result":
                tool_id = item.get("tool_use_id")
                if tool_id and tool_id in index:
                    return index[tool_id]
    for key in ("toolUseID", "tool_use_id"):
        tool_id = rec.get(key)
        if tool_id and tool_id in index:
            return index[tool_id]
    tur = rec.get("toolUseResult") or {}
    if isinstance(tur, dict):
        tool_id = tur.get("tool_use_id") or tur.get("toolUseID")
        if tool_id and tool_id in index:
            return index[tool_id]
        fallback = tur.get("toolName")
        if fallback:
            return fallback
    return rec.get("toolUseName") or "?"


def extract_frictions(path: Path) -> Iterator[dict]:
    """Friction events of one transcript, with raw evidence: see redact_events."""
    session = path.stem
    tool_index = build_tool_index(path)
    last_user_prompt = ""
    for rec in iter_jsonl(path):
        rtype = rec.get("type")
        ts = rec.get("timestamp", "")

        if is_user_prompt(rec):
            last_user_prompt = first_text(rec.get("message", {}).get("content")) or ""

        meta = meta_hook_record(rec)
        if meta:
            kind, signature, evidence = meta
            yield {
                "session": session,
                "ts": ts,
                "kind": kind,
                "tool": "-",
                "signature": signature,
                "evidence": evidence,
            }
            continue

        # User interrupt markers (sit in user messages)
        if rtype == "user":
            msg = rec.get("message", {})
            content = msg.get("content")
            text = first_text(content)
            if text and INTERRUPT_RE.match(text):
                yield {
                    "session": session,
                    "ts": ts,
                    "kind": "user_interrupt",
                    "tool": "-",
                    "signature": "interrupt:user",
                    "evidence": text,
                }
                continue
            # Tool results embedded in user messages carry is_error
            tur = rec.get("toolUseResult") or {}
            if not isinstance(tur, dict):
                tur = {"content": tur}
            is_error = tur.get("is_error") or (
                isinstance(content, list)
                and any(
                    isinstance(i, dict)
                    and i.get("type") == "tool_result"
                    and i.get("is_error")
                    for i in content
                )
            )
            if is_error:
                tool = lookup_tool_name(rec, tool_index)
                raw = text or json.dumps(tur)
                body = text or raw[:EVIDENCE_MAX_CHARS]
                if CLASSIFIER_DENIAL_RE.match(body):
                    kind = "classifier_denial"
                elif HOOK_BLOCK_RE.search(body):
                    kind = "hook_block"
                elif USER_REJECT_RE.search(body):
                    kind = "user_reject"
                elif (
                    tool == "Bash"
                    and "git push" in body.lower()
                    and PUSH_PR_RE.search(body)
                ):
                    kind = "push_to_pr_branch"
                else:
                    kind = "tool_error"
                event = {
                    "session": session,
                    "ts": ts,
                    "kind": kind,
                    "tool": tool,
                    "signature": canonical_signature(kind, tool, body),
                    "evidence": raw,
                }
                # Only stamped hook blocks gain the two keys, so every other
                # event stays byte-identical to the pre-#3220 parser's output.
                stamp = build_stamp(body) if kind == "hook_block" else None
                if stamp:
                    event["plugin"], event["version"] = stamp
                yield event

        elif rtype == "assistant":
            msg = rec.get("message", {})
            for item in msg.get("content", []) or []:
                if isinstance(item, dict) and item.get("type") == "tool_use":
                    if item.get("name") == "ExitPlanMode":
                        plan = ""
                        inp = item.get("input") or {}
                        if isinstance(inp, dict):
                            plan = inp.get("plan", "")
                        kind = classify_plan_mode(last_user_prompt)
                        if kind == "plan_mode":
                            yield {
                                "session": session,
                                "ts": ts,
                                "kind": kind,
                                "tool": "ExitPlanMode",
                                "signature": canonical_signature(
                                    kind, "ExitPlanMode", plan
                                ),
                                "evidence": str(plan),
                            }


def list_prefixes(roots: list[Path], since: datetime | None) -> int:
    """The #2659 class sweep, as a diagnostic.

    Stop feedback went unparsed because nothing enumerated the record classes
    the transcripts actually contain. This counts every hook-output prefix in
    the window and names the branch that handles it: `classified` (keyed to a
    hook) or `generic` (surfaced as hook_feedback, but nobody keyed it yet).
    """
    counts: dict[tuple[str, str], int] = {}
    stop_unclassified = 0
    files = 0
    for path in iter_transcripts(roots, since):
        files += 1
        for rec in iter_jsonl(path):
            meta = meta_hook_record(rec)
            if not meta:
                continue
            m = META_HOOK_RE.match(first_text(rec["message"]["content"]))
            key = (m.group(1), m.group(2))
            counts[key] = counts.get(key, 0) + 1
            if meta[1] == "stop:unclassified":
                stop_unclassified += 1
    generic = [k for k in counts if k != ("Stop", "feedback")]
    print("=== HOOK FEEDBACK PREFIXES ===")
    print(f"TRANSCRIPTS={files}")
    for event, flavor in sorted(counts):
        handled = "classified" if (event, flavor) == ("Stop", "feedback") else "generic"
        print(
            f"PREFIX={event} hook {flavor} COUNT={counts[(event, flavor)]} HANDLED={handled}"
        )
    print(f"STOP_UNCLASSIFIED={stop_unclassified}")
    print(f"STATUS={'WARN' if generic else 'OK'}")
    print(f"ISSUE_COUNT={len(generic)}")
    print("=== END HOOK FEEDBACK PREFIXES ===")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument(
        "--since", default="7d", help="Time window (e.g. 7d, 24h, ISO timestamp)"
    )
    ap.add_argument(
        "--root",
        action="append",
        default=[],
        help="Transcript root (repeatable). Defaults to ~/.claude/projects",
    )
    ap.add_argument("--out", default="-", help="Output path; '-' for stdout")
    ap.add_argument(
        "--list-prefixes",
        action="store_true",
        help="Report every '<Event> hook feedback|error:' prefix seen in isMeta "
        "records and whether a dedicated parser branch handles it",
    )
    args = ap.parse_args()

    roots = [Path(r) for r in args.root] or [DEFAULT_ROOT]
    since = parse_since(args.since)
    if args.list_prefixes:
        return list_prefixes(roots, since)
    out = sys.stdout if args.out == "-" else open(args.out, "w", encoding="utf-8")

    total_files = 0
    events: list[dict] = []
    try:
        for path in iter_transcripts(roots, since):
            total_files += 1
            events.extend(extract_frictions(path))
        redactor = redact_events(events)
        for ev in events:
            out.write(json.dumps(ev, ensure_ascii=False) + "\n")
    finally:
        if out is not sys.stdout:
            out.close()

    sys.stderr.write(
        f"parsed {total_files} transcript(s), emitted {len(events)} friction event(s), "
        f"redacted with {redactor}\n"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
