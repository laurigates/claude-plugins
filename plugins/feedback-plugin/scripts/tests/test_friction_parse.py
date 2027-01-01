#!/usr/bin/env python3
"""Regression tests for friction_parse.py.

Run: python3 plugins/feedback-plugin/scripts/tests/test_friction_parse.py
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
PARSER = HERE.parent / "friction_parse.py"
FIXTURES = HERE / "fixtures"
REPO_ROOT = HERE.parents[3]

HOOK_SCRIPT = REPO_ROOT / "plugins" / "hooks-plugin" / "hooks" / "bash-antipatterns.sh"


def deployed_head_tail_block_message() -> str:
    """Extract the head/tail block message from the DEPLOYED hook source.

    A retyped copy of the message is not the message: its byte length is what
    decides whether the tail survives truncation, so the fixture must be built
    from the shipped text, not from an approximation of it.
    """
    raw = subprocess.run(
        [
            "sed",
            "-n",
            '/if ast_matched "head-tail-read"; then/,/^    fi$/p',
            str(HOOK_SCRIPT),
        ],
        capture_output=True,
        text=True,
        check=True,
    ).stdout
    start = raw.index('block "') + len('block "')
    end = raw.rindex('"')
    return raw[start:end].replace('\\"', '"')


def fixture_evidence_source(fixture_dir: Path) -> str:
    """The untruncated tool_result content the fixture feeds the parser."""
    for line in (fixture_dir / "t.jsonl").read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        rec = json.loads(line)
        for item in rec.get("message", {}).get("content", []) or []:
            if isinstance(item, dict) and item.get("type") == "tool_result":
                return item["content"]
    raise AssertionError(f"no tool_result in {fixture_dir}")


def _run_parser_at(parser: Path, fixture_dir: Path) -> list[dict]:
    """Run an arbitrary parser build over a fixture (used by the dual run)."""
    proc = subprocess.run(
        [sys.executable, str(parser), "--root", str(fixture_dir), "--since", "3650d"],
        capture_output=True,
        text=True,
        check=True,
    )
    return [json.loads(line) for line in proc.stdout.splitlines() if line.strip()]


def run_parser(fixture_dir: Path) -> list[dict]:
    return _run_parser_at(PARSER, fixture_dir)


def test_plan_mode_legitimate_is_not_emitted():
    """Regression: ExitPlanMode on a change request must not emit plan_mode.

    Before the fix, every ExitPlanMode collapsed to plan:entered-plan-mode
    regardless of the preceding prompt, which inflated the cluster past
    --min-count 3 for legitimate plan-mode entries. (Issue #1061)
    """
    events = run_parser(FIXTURES / "plan_mode_legitimate")
    plan_events = [e for e in events if e["kind"] == "plan_mode"]
    assert not plan_events, f"expected 0 plan_mode events, got {plan_events}"


def test_plan_mode_qa_is_emitted():
    """ExitPlanMode after a 'how does X work?' prompt must still fire."""
    events = run_parser(FIXTURES / "plan_mode_qa")
    plan_events = [e for e in events if e["kind"] == "plan_mode"]
    assert len(plan_events) == 2, f"expected 2 plan_mode events, got {plan_events}"
    for ev in plan_events:
        assert ev["signature"] == "plan:entered-plan-mode", ev


def test_bash_antipatterns_blocked_format_classifies_by_pattern():
    """Regression: new BLOCKED-format hook output from PR #1378 must
    classify into specific sub-signatures, not the generic
    `hook:unclassified` bucket.

    Before this fix the parser only knew the old REMINDER-format needle
    table (branch-protection / pr metadata / conventional commit /
    gitleaks / pre-commit), so 26 of 29 BLOCKED-format bash-antipatterns
    events in the W22 friction window fell through to `hook:unclassified`.
    See ~/.claude/rules/friction/2026-W22-frictions.md "Proposed changes"
    #1 for the analysis.
    """
    events = run_parser(FIXTURES / "hook_block_bash_antipatterns")
    by_sig: dict[str, int] = {}
    for ev in events:
        by_sig[ev["signature"]] = by_sig.get(ev["signature"], 0) + 1

    # All 8 events should classify as hook_block kind with a specific signature.
    hook_blocks = [e for e in events if e["kind"] == "hook_block"]
    assert len(hook_blocks) == 8, (
        f"expected 8 hook_block events, got {len(hook_blocks)}: {events}"
    )

    # No event should fall through to the generic unclassified bucket.
    assert "hook:unclassified" not in by_sig, (
        f"BLOCKED-format events leaked into hook:unclassified: {by_sig}"
    )

    # Specific sub-signatures from PR #1378 substitution-format upgrade.
    assert by_sig.get("hook:bash-antipatterns:grep-rg") == 2, by_sig
    assert by_sig.get("hook:bash-antipatterns:find") == 1, by_sig
    assert by_sig.get("hook:bash-antipatterns:cat-head-tail") == 3, by_sig
    # Forward-compat: unrecognized bash-antipatterns BLOCKED format goes
    # to :other rather than disappearing into hook:unclassified.
    assert by_sig.get("hook:bash-antipatterns:other") == 1, by_sig
    # Sibling hook scripts classify by name, not bucketed as unclassified.
    assert by_sig.get("hook:secret-protection") == 1, by_sig


def test_tool_use_id_resolves_to_bash():
    """Regression: parser must resolve tool_use_id -> tool_name via assistant index.

    Before the fix, user-side tool errors reported tool='?' because neither
    toolUseName nor toolUseResult.toolName are populated on user records.
    (Issue #1059)
    """
    events = run_parser(FIXTURES / "bash_tool_error")
    tools = [e["tool"] for e in events]
    assert "?" not in tools, (
        f"parser emitted tool='?' for {len(events)} event(s): {events}"
    )
    by_kind = {e["kind"]: e for e in events}
    assert "tool_error" in by_kind, (
        f"expected tool_error event, got kinds={list(by_kind)}"
    )
    assert by_kind["tool_error"]["tool"] == "Bash", by_kind["tool_error"]
    assert by_kind["tool_error"]["signature"].startswith("error:bash"), by_kind[
        "tool_error"
    ]
    assert "user_reject" in by_kind, (
        f"expected user_reject event, got kinds={list(by_kind)}"
    )
    assert by_kind["user_reject"]["tool"] == "Edit", by_kind["user_reject"]
    assert by_kind["user_reject"]["signature"] == "reject:edit", by_kind["user_reject"]


def test_not_found_signature_matches_only_shell_forms():
    """Regression: `error:bash:not-found` must not absorb every payload that
    happens to say "not found".

    The signature regex used a bare `\\bnot found\\b`, so any tool output
    reporting an absent *thing* (kubectl `pods "x" not found`, Blender
    `enum "X" not found`) was clustered as a shell/PATH lookup failure. In the
    W32 window that made `error:bash:not-found` the 3rd-largest signature by
    raw count -- 28 events / 20 sessions -- of which exactly 1 was genuine
    (3.6%), a 4.7x growth in the artifact over W31's 6 events.
    See ~/.claude/friction-reports/2026-W32-frictions.md.
    """
    events = run_parser(FIXTURES / "regex_overmatch")

    kubectl = next(e for e in events if "Error from server" in e["evidence"])
    assert kubectl["signature"] == "error:bash", (
        f"kubectl NotFound must not classify as not-found: {kubectl}"
    )

    blender = next(e for e in events if "bpy_struct" in e["evidence"])
    assert blender["signature"] == "error:bash", (
        f"Blender enum lookup must not classify as not-found: {blender}"
    )

    pnpm = next(e for e in events if "pnpm" in e["evidence"])
    assert pnpm["signature"] == "error:bash:not-found", (
        f"a real `command not found` must still classify as not-found: {pnpm}"
    )


def test_exit_code_2_is_not_a_hook_block():
    """Regression: `hook_block` must be identified by the harness's own
    wrapper prose, never by a bare "exit code 2" appearing in tool output.

    `ugrep` exits 2 on a missing file and says so in its output, so those
    events landed in `hook_block` and fell through to `hook:unclassified`.
    In W32 that was 6 events -- 27% of all `hook_block` events were not hook
    blocks at all, silently inflating the hook-friction numbers the weekly
    report is built on.
    """
    events = run_parser(FIXTURES / "regex_overmatch")

    ugrep = next(e for e in events if "ugrep" in e["evidence"])
    assert ugrep["kind"] == "tool_error", (
        f"exit-code-2 tool output must not classify as hook_block: {ugrep}"
    )
    assert ugrep["signature"] != "hook:unclassified", ugrep

    hook = next(e for e in events if "PreToolUse:Bash hook error" in e["evidence"])
    assert hook["kind"] == "hook_block", (
        f"a real PreToolUse hook error must still classify as hook_block: {hook}"
    )
    assert hook["signature"] == "hook:bash-antipatterns:cat-head-tail", hook


def test_evidence_budget_reaches_hook_message_tail():
    """Regression: `evidence` must survive far enough to carry the marker that
    distinguishes the post-#2148 head/tail block message from its ancestor.

    The harness wraps a hook block as
    "PreToolUse:Bash hook error: [bash <abs-path>/bash-antipatterns.sh]: ...",
    so the hook's own prose starts ~150 chars in. At the former 400-char
    truncation the message was cut before "This fires only when the read is the
    WHOLE command", making the current message indistinguishable from the
    pre-#2148 one in parser output. In the W33 window that manufactured 12
    phantom "legacy" hook blocks: a naive read of parser output gave 15
    post-fix / 12 legacy, while recovering the same events from the raw
    transcripts gave 27 / 0.
    See ~/.claude/friction-reports/2026-W33-frictions.md.
    """
    fixture = FIXTURES / "evidence_budget"
    marker = "WHOLE command"

    # Fixture validity: the marker must genuinely sit past the old boundary,
    # or this test would pass against the unpatched constant.
    source = fixture_evidence_source(fixture)
    offset = source.index(marker)
    assert offset > 400, (
        f"fixture does not exercise the truncation: marker at char {offset}"
    )

    # The fixture must carry the message the hook actually ships, byte for byte.
    deployed = deployed_head_tail_block_message()
    assert deployed in source, (
        "fixture drifted from plugins/hooks-plugin/hooks/bash-antipatterns.sh; "
        "regenerate it from the deployed block message"
    )

    events = run_parser(fixture)
    hook_blocks = [e for e in events if e["kind"] == "hook_block"]
    assert len(hook_blocks) == 1, f"expected 1 hook_block event, got {events}"

    evidence = hook_blocks[0]["evidence"]
    assert marker in evidence, (
        f"evidence truncated before the message tail (len={len(evidence)}, "
        f"marker at {offset} in the source): {evidence!r}"
    )


def test_worktree_isolation_splits_out_of_generic_error_bash():
    """Regression: the harness's worktree-isolation refusal must carry its own
    signature instead of falling into the generic `error:bash` bucket.

    The guard is emitted by the Claude Code binary (2.1.231-2.1.233), not by a
    hook, so it never carries the PreToolUse wrapper `HOOK_BLOCK_RE` keys on
    and lands in `tool_error`. In the W34 window it was 176 events: 52.0% of
    the `error:bash` bucket and 31.8% of ALL friction. Merged into the bucket
    it made `error:bash` clear both of W33's pre-registered escalation axes
    (85.1% prevalence / 64.9% repeat) while the residual was flat against W33
    (64.9% / 52.7% vs 65.6% / 52.5%) -- i.e. the gate fired on a confound.
    See ~/.claude/friction-reports/2026-W34-frictions.md (PR-READY 2).
    """
    events = run_parser(FIXTURES / "worktree_isolation")
    by_sig = {e["signature"]: e for e in events}

    # No guard refusal may remain in the generic bucket...
    guard = [e for e in events if "isolated in the worktree" in e["evidence"]]
    assert len(guard) == 4, f"expected 4 guard events, got {len(guard)}: {events}"
    for ev in guard:
        assert ":worktree-isolation:" in ev["signature"], (
            f"guard refusal left in the generic bucket: {ev}"
        )

    # ...and the variants split by OWNER, which is the point of the split.
    assert "error:bash:worktree-isolation:unverifiable" in by_sig, (
        f"missing the upstream-false-positive variant: {sorted(by_sig)}"
    )
    assert "error:bash:worktree-isolation:cross-repo" in by_sig, (
        f"missing the dispatch-defect variant: {sorted(by_sig)}"
    )
    assert "error:bash:worktree-isolation:worktree-gone" in by_sig, (
        f"missing the cleanup-defect variant: {sorted(by_sig)}"
    )

    # Ordering trap: the worktree-gone message also names the "shared
    # checkout" (as the recovery target), so a cross-repo test placed first
    # would swallow it.
    gone = by_sig["error:bash:worktree-isolation:worktree-gone"]
    assert "shared checkout" in gone["evidence"], (
        "fixture no longer exercises the ordering trap; regenerate it from a "
        "real working-directory-gone refusal"
    )

    # The guard also fires on Monitor's shell argument (9 of the W34 176), so
    # the signature stays tool-keyed rather than hardcoding `bash`.
    assert "error:monitor:worktree-isolation:unverifiable" in by_sig, (
        f"Monitor-tool guard events must not be flattened into bash: {sorted(by_sig)}"
    )


def test_plain_bash_error_still_classifies_as_error_bash():
    """Control: an ordinary Bash failure keeps the generic `error:bash` key.

    The split must move only the guard refusals; a zero-delta on every other
    signature is what makes W35's `error:bash` reading comparable to W33's.
    """
    events = run_parser(FIXTURES / "worktree_isolation")
    plain = [e for e in events if "isolated in the worktree" not in e["evidence"]]
    assert len(plain) == 1, f"expected 1 non-guard event, got {plain}"
    assert plain[0]["signature"] == "error:bash", (
        f"a plain bash error must stay in the generic bucket: {plain[0]}"
    )


# --------------------------------------------------------------------------
# Auto-mode classifier denials keyed by reason (issue #3365)
# --------------------------------------------------------------------------

CLASSIFIER_FIXTURE = FIXTURES / "classifier_denial"
CLASSIFIER_LEAD = (
    "Permission for this action was denied by the Claude Code auto mode classifier"
)
CLUSTER_SCRIPT = HERE.parent / "friction_cluster.py"


def test_classifier_denials_key_by_reason():
    """Regression: a classifier denial carries `classifier:<reason>`, not the
    generic `error:<tool>` bucket.

    Before #3365 every denial fell into `error:bash` (or `error:<tool>`), so
    the W45 report could count 31 denials in 25 sessions but not say which
    reason was rising. The fixture's denial text is a real tool_result with
    only the bracketed reason substituted; the two named reasons are the two
    seen in real transcripts.
    """
    events = run_parser(CLASSIFIER_FIXTURE)
    denials = [e for e in events if e["kind"] == "classifier_denial"]
    sigs = sorted(e["signature"] for e in denials)
    assert sigs == [
        "classifier:destructive-or-unwanted",
        "classifier:other",
        "classifier:other",
        "classifier:undermining-oversight",
        "classifier:undermining-oversight",
    ], f"unexpected classifier signatures: {sigs}"

    # The tool stays on the event, out of the signature: a denial reason is
    # the same cluster whichever tool the classifier refused.
    webfetch = [e for e in denials if e["tool"] == "WebFetch"]
    assert len(webfetch) == 1 and webfetch[0]["signature"] == "classifier:other", (
        f"an unknown reason must land in classifier:other, tool kept: {webfetch}"
    )
    for ev in denials:
        assert ev["evidence"].startswith(CLASSIFIER_LEAD), ev


def test_classifier_denial_quoted_in_output_is_not_a_denial():
    """Control: only a result that IS a denial is keyed as one.

    A failing command whose output quotes a denial (a grep over transcripts)
    stays `error:bash`, an ordinary failure stays `error:bash`, and a
    successful result quoting the text is no event at all.
    """
    events = run_parser(CLASSIFIER_FIXTURE)
    assert len(events) == 7, f"expected 5 denials + 2 controls, got {len(events)}"
    controls = [e for e in events if e["kind"] != "classifier_denial"]
    assert [e["signature"] for e in controls] == ["error:bash", "error:bash"], controls
    assert any(CLASSIFIER_LEAD in e["evidence"] for e in controls), (
        "fixture no longer exercises the quoted-denial control"
    )


def test_classifier_needle_table_keeps_other_as_fallback():
    """Each needle maps to a fixed slug and nothing outside the table is
    invented: an unmatched reason and a missing reason both read `other`.

    That `other` share is the needle table's maintenance signal (#3365's
    acceptance bar: under 20% of classifier events).
    """
    mod = _parser_module()
    lead = CLASSIFIER_LEAD + "."
    assert (
        mod.canonical_signature(
            "classifier_denial", "Bash", f"{lead} Reason: [Undermining Oversight]."
        )
        == "classifier:undermining-oversight"
    )
    assert (
        mod.canonical_signature(
            "classifier_denial",
            "Bash",
            f"{lead} Reason: [Destructive or Unwanted Actions].",
        )
        == "classifier:destructive-or-unwanted"
    )
    assert (
        mod.canonical_signature(
            "classifier_denial", "Bash", f"{lead} Reason: [Brand New]."
        )
        == "classifier:other"
    )
    assert (
        mod.canonical_signature("classifier_denial", "Bash", lead) == "classifier:other"
    )
    # Needle text outside the reason clause must not key the event.
    assert (
        mod.canonical_signature(
            "classifier_denial",
            "Bash",
            f"{lead} Reason: [Brand New]. Undermining Oversight",
        )
        == "classifier:other"
    )


def test_classifier_unauthorized_access_has_own_slug():
    """2026-W49: all 7 classifier:other events (26.9% of 26) were
    `[Unauthorized Access]`, above #3365's 20% needle bar."""
    mod = _parser_module()
    lead = CLASSIFIER_LEAD + "."
    assert (
        mod.canonical_signature(
            "classifier_denial", "Bash", f"{lead} Reason: [Unauthorized Access]."
        )
        == "classifier:unauthorized-access"
    )


def test_merge_method_block_is_not_a_conventional_commit_block():
    """2026-W49: a MERGE METHOD block whose rule text says "independent
    conventional commits" was keyed hook:conventional-commit."""
    mod = _parser_module()
    for body in (
        "MERGE METHOD: o/r#98 should be merged with --rebase, not --squash. "
        "rule: independent_commits \u2014 2 independent conventional commits",
        "MERGE METHOD: o/r#267 should be merged with --squash, not --rebase. "
        "rule: single_concern \u2014 every commit is feat(providers)",
    ):
        ev = f"PreToolUse:Bash hook error: [command hook 9]: {body}"
        assert mod.canonical_signature("hook_block", "Bash", ev) == "hook:merge-method"
    # The conventional-commit needle still keys its own hook.
    assert (
        mod.canonical_signature(
            "hook_block",
            "Bash",
            "PreToolUse:Bash hook error: [command hook 3]: conventional commit format required",
        )
        == "hook:conventional-commit"
    )


def test_classifier_signatures_reach_clusters_json():
    """#3365 acceptance: `clusters.json` contains a `classifier:<reason>` signature."""
    events = run_parser(CLASSIFIER_FIXTURE)
    proc = subprocess.run(
        [
            sys.executable,
            str(CLUSTER_SCRIPT),
            "--in",
            "-",
            "--min-count",
            "2",
            "--out",
            "-",
            "--installed-plugins",
            "",
        ],
        input="".join(json.dumps(e) + "\n" for e in events),
        capture_output=True,
        text=True,
        check=True,
    )
    clusters = json.loads(proc.stdout)
    actionable = {p["signature"]: p for p in clusters["actionable"]}
    assert "classifier:undermining-oversight" in actionable, sorted(actionable)
    assert actionable["classifier:undermining-oversight"]["count"] == 2
    # Measured, never prescribed: a rule file cannot change the classifier.
    assert actionable["classifier:undermining-oversight"]["kind"] == "watch"


def test_dual_parser_classifier_split_moves_only_denials():
    """Old and new parser over the classifier fixture: the only change is that
    denial events move from `tool_error` / `error:<tool>` to
    `classifier_denial` / `classifier:<reason>`, with session, ts, tool and
    evidence byte-identical. The controls do not move.
    """
    base_ref = os.environ.get("FRICTION_DUAL_PARSER_BASE", "origin/main")
    show = subprocess.run(
        [
            "git",
            "-C",
            str(REPO_ROOT),
            "show",
            f"{base_ref}:{PARSER.relative_to(REPO_ROOT)}",
        ],
        capture_output=True,
        text=True,
    )
    if show.returncode != 0:
        print(f"  SKIP classifier dual-parser check: `git show {base_ref}:...` failed")
        return
    with tempfile.TemporaryDirectory() as tmp:
        baseline = Path(tmp) / "friction_parse_base.py"
        baseline.write_text(show.stdout, encoding="utf-8")
        old = _run_parser_at(baseline, CLASSIFIER_FIXTURE)
    new = run_parser(CLASSIFIER_FIXTURE)
    assert len(old) == len(new) == 7, (len(old), len(new))
    moved = 0
    for o, n in zip(old, new):
        same = ("session", "ts", "tool", "evidence")
        assert {k: o[k] for k in same} == {k: n[k] for k in same}, (o, n)
        if o == n:
            continue
        assert n["kind"] == "classifier_denial" and n["signature"].startswith(
            "classifier:"
        ), n
        assert o["kind"] == "tool_error" and o["signature"].startswith("error:"), o
        moved += 1
    # Post-merge the baseline keys denials too and nothing moves.
    if any(e["kind"] == "classifier_denial" for e in old):
        assert moved == 0, moved
    else:
        assert moved == 5, f"expected the 5 denials to move, saw {moved}"


# --------------------------------------------------------------------------
# hook:bash-antipatterns:other -> eight detector signatures (issue #2420)
# --------------------------------------------------------------------------

DETECTOR_FIXTURE = FIXTURES / "hook_detector_split"

# The eight REMINDER-format detectors the catch-all used to hide, with the
# W35 per-detector reading that justified splitting them. Merged, the bucket
# read 74 ev / 45 sess / 42.9% prevalence / 42.2% same-session repeat; every
# detector individually teaches well (max 15.2% repeat besides `awk`, n=2
# sessions), so the 42.2% was an aggregation artifact.
# echo-write was the eighth until #3175 demoted `echo/printf > file` to a
# non-blocking nudge, which emits no block message for a needle to match.
DETECTOR_SIGNATURES = (
    "hook:bash-antipatterns:sed-inplace",
    "hook:bash-antipatterns:timeout",
    "hook:bash-antipatterns:git-add-broad",
    "hook:bash-antipatterns:commit-heredoc",
    "hook:bash-antipatterns:awk-edit",
    "hook:bash-antipatterns:test-grep-chain",
    "hook:bash-antipatterns:net-pipe-shell",
)


def _bash_safety_rebucket(before: dict, after: dict) -> bool:
    """The one bucket move the #2788 split permits outside `:other`.

    bash-safety.sh blocks used to come from bash-antipatterns.sh. A baseline
    parser that predates the split reads the new `[bash .../bash-safety.sh]`
    prefix as `hook:unclassified`; the current parser keeps those blocks on
    their `hook:bash-antipatterns:*` detector keys. Once the baseline carries
    the split, this matches nothing.

    The 2026-W46 `[command hook N]` wrapper (Claude Code 2.1.317+) is the
    second permitted move: a baseline without the unstamped-needle match reads
    those blocks as `hook:unclassified`.
    """
    return (
        before["signature"] == "hook:unclassified"
        and after["signature"].startswith("hook:bash-antipatterns:")
        and (
            "bash-safety.sh" in before["evidence"]
            or "[command hook" in before["evidence"]
        )
        and before["evidence"] == after["evidence"]
    )


def _detector_generator():
    """The fixture generator module, imported for its hook-source extractor.

    One implementation of `block_messages` serves both the generator and this
    drift guard, so the guard cannot pass against a parsing bug the generator
    shares.
    """
    import importlib.util

    spec = importlib.util.spec_from_file_location(
        "hook_detector_split_generate", DETECTOR_FIXTURE / "generate.py"
    )
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod  # before exec_module (#3805)
    spec.loader.exec_module(mod)
    return mod


def test_hook_other_dissolves_into_eight_detector_signatures():
    """Regression: each bash-antipatterns detector gets its own cluster key.

    Before the split, eight distinct detectors shared
    `hook:bash-antipatterns:other`. In the 2026-W35 window that made it the
    second-largest cluster in the corpus (74 ev / 42.9% prevalence, up from
    46 ev / 27.2% in W34) with a 42.2% same-session repeat rate that belonged
    to no detector in it -- and, because they shared one signature, no
    per-detector escalation gate could be written at all. See issue #2420.
    """
    events = run_parser(DETECTOR_FIXTURE)
    by_sig: dict[str, int] = {}
    for ev in events:
        by_sig[ev["signature"]] = by_sig.get(ev["signature"], 0) + 1

    for sig in DETECTOR_SIGNATURES:
        assert by_sig.get(sig) == 1, (
            f"detector {sig} did not populate -- an empty bucket and a broken "
            f"needle look identical here: {by_sig}"
        )

    # `:other` survives as a fallback, holding only the two deliberate
    # non-members: the cat-write near-miss and a wholly unknown message.
    assert by_sig.get("hook:bash-antipatterns:other") == 2, (
        f"`:other` must keep catching unmatched messages: {by_sig}"
    )


def test_detector_ordering_keeps_cat_write_out_of_echo_write():
    """Ordering pin: a shared lead-in must not swallow a sibling detector.

    `cat > file` says "Use the Write tool instead of ...", as the echo-write
    block did before #3175, so a needle keyed on that phrase rather than a
    quoted token would absorb cat-write blocks into a sibling silently --
    the shape PR #2421 hit, where a loose `cross-repo` test placed ahead of
    `worktree-gone` swallowed all 29 of the latter.
    """
    events = run_parser(DETECTOR_FIXTURE)
    cat_write = [e for e in events if "instead of 'cat > file'" in e["evidence"]]
    assert len(cat_write) == 1, (
        f"fixture no longer exercises the shared-lead-in trap: {cat_write}"
    )
    assert cat_write[0]["signature"] == "hook:bash-antipatterns:other", (
        f"cat-write was swallowed by a sibling detector: {cat_write[0]}"
    )

    # Control for that negative: a sibling REMINDER-format detector DID
    # match, so the assertion above reflects ordering and not a dead table.
    sed_inplace = [
        e for e in events if e["signature"] == "hook:bash-antipatterns:sed-inplace"
    ]
    assert len(sed_inplace) == 1, (
        f"sed-inplace did not fire, so the cat-write assertion proves nothing: "
        f"{[e['signature'] for e in events]}"
    )


def test_detector_fixture_matches_deployed_hook():
    """The fixture must carry the messages the hook actually ships.

    A retyped message reads identically in a diff while matching a needle the
    real hook never emits, so a broken split and a clean one would produce the
    same-looking fixture. Regenerate with
    `python3 plugins/feedback-plugin/scripts/tests/fixtures/hook_detector_split/generate.py`.
    """
    gen = _detector_generator()
    messages = [msg for _script, msg in gen.deployed()]

    # Compare DECODED tool_result bodies, not the raw JSON: encoding choices
    # (ensure_ascii, escaping) would otherwise masquerade as drift.
    bodies = []
    for line in (DETECTOR_FIXTURE / "t.jsonl").read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        for item in json.loads(line).get("message", {}).get("content", []) or []:
            if isinstance(item, dict) and item.get("type") == "tool_result":
                bodies.append(item["content"])
    fixture_text = "\n".join(bodies)

    for needle, _command, expected_sig in gen.DETECTORS:
        deployed = gen.select(messages, needle)
        assert deployed in fixture_text, (
            f"fixture drifted from plugins/hooks-plugin/hooks/bash-{{antipatterns,safety}}.sh for "
            f"{expected_sig}; regenerate it from the deployed block message"
        )
        assert expected_sig in DETECTOR_SIGNATURES, (
            f"generator and test disagree on the detector set: {expected_sig}"
        )


def test_dual_parser_only_other_events_change_bucket():
    """The identical-input check: old and new parser over the SAME fixture.

    The only permitted difference is `hook:bash-antipatterns:other` events
    moving into one of the eight new keys. An event that changes bucket
    elsewhere, disappears, or shifts a count in an unrelated signature is a
    defect -- a re-signature pass that quietly re-buckets neighbouring
    clusters breaks week-over-week comparability without failing anything.

    Structurally the containment is guaranteed (the detector table is
    appended after every pre-existing check, so nothing that matched before
    can reach it), but the guarantee is only worth what a run of both
    parsers over real event shapes says it is.
    """
    base_ref = os.environ.get("FRICTION_DUAL_PARSER_BASE", "origin/main")
    show = subprocess.run(
        [
            "git",
            "-C",
            str(REPO_ROOT),
            "show",
            f"{base_ref}:{PARSER.relative_to(REPO_ROOT)}",
        ],
        capture_output=True,
        text=True,
    )
    if show.returncode != 0:
        print(
            f"  SKIP dual-parser check: `git show {base_ref}:...` failed "
            f"({show.stderr.strip()[:120]})"
        )
        return

    with tempfile.TemporaryDirectory() as tmp:
        baseline = Path(tmp) / "friction_parse_base.py"
        baseline.write_text(show.stdout, encoding="utf-8")
        old = _run_parser_at(baseline, DETECTOR_FIXTURE)

    new = run_parser(DETECTOR_FIXTURE)

    # Non-vacuity: a baseline that emitted nothing would make every
    # comparison below trivially true.
    assert old, "baseline parser produced no events -- harness broken, not a clean run"
    assert len(old) == len(new), (
        f"event count changed under the split: {len(old)} -> {len(new)}"
    )

    detectors = set(DETECTOR_SIGNATURES)
    catchall = "hook:bash-antipatterns:other"
    moved = 0
    for before, after in zip(old, new):
        assert (before["session"], before["ts"]) == (after["session"], after["ts"]), (
            f"event streams misaligned at {before['ts']}"
        )
        for field in ("kind", "tool", "evidence"):
            assert before[field] == after[field], (
                f"{field} drifted for {before['ts']}: "
                f"{before[field]!r} -> {after[field]!r}"
            )
        if before["signature"] == after["signature"]:
            continue
        if _bash_safety_rebucket(before, after):
            continue
        assert before["signature"] == catchall and after["signature"] in detectors, (
            f"illegal bucket move at {before['ts']}: "
            f"{before['signature']} -> {after['signature']}"
        )
        moved += 1

    # Two regimes, because the baseline moves. Pre-merge, `origin/main` is the
    # unsplit parser and every detector must migrate. Post-merge it already
    # carries the split, `moved` is legitimately 0, and demanding 8 would turn
    # this into a test that fails the day it lands. Which regime applies is
    # read off the BASELINE's own output, not off a date or a branch name.
    if any(ev["signature"] in detectors for ev in old):
        assert moved == 0, (
            f"baseline already carries the split, so no event may change "
            f"bucket, yet {moved} did"
        )
    else:
        assert moved == len(DETECTOR_SIGNATURES), (
            f"expected all {len(DETECTOR_SIGNATURES)} detectors to move out of "
            f"`{catchall}`, saw {moved}"
        )

    # Every signature outside the split must be byte-identical.
    def counts(events: list[dict]) -> dict[str, int]:
        out: dict[str, int] = {}
        for ev in events:
            out[ev["signature"]] = out.get(ev["signature"], 0) + 1
        return out

    # Count the baseline as if the #2788 re-bucket had already happened, so
    # every other signature must still match exactly.
    old_effective = [
        after if _bash_safety_rebucket(before, after) else before
        for before, after in zip(old, new)
    ]
    before_counts, after_counts = counts(old_effective), counts(new)
    for sig in set(before_counts) | set(after_counts):
        if sig == catchall or sig in detectors:
            continue
        assert before_counts.get(sig, 0) == after_counts.get(sig, 0), (
            f"unrelated signature {sig} shifted: "
            f"{before_counts.get(sig, 0)} -> {after_counts.get(sig, 0)}"
        )

    # ...and there must BE unrelated signatures, or the loop above asserted
    # nothing. The fixture carries hook and tool_error controls for this.
    unrelated = {s for s in before_counts if s != catchall and s not in detectors}
    assert len(unrelated) >= 4, (
        f"fixture lacks enough control signatures to make the no-drift "
        f"assertion meaningful: {sorted(unrelated)}"
    )


STOP_FIXTURE = FIXTURES / "stop_hook_feedback"
META_FIXTURE = FIXTURES / "meta_hook_records"
POLLUTION_FIXTURE = FIXTURES / "meta_prompt_pollution"
META_KINDS = {"stop_hook_feedback", "hook_feedback"}


def _stop_generator():
    """Load the fixture generator, which extracts reasons from the deployed hooks."""
    import importlib.util

    spec = importlib.util.spec_from_file_location(
        "stop_gen", STOP_FIXTURE / "generate.py"
    )
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod  # before exec_module (#3805)
    spec.loader.exec_module(mod)
    return mod


def _parser_module():
    import importlib.util

    spec = importlib.util.spec_from_file_location("friction_parse_mod", PARSER)
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod  # before exec_module (#3805)
    spec.loader.exec_module(mod)
    return mod


BUILD_STAMP_FIXTURE = FIXTURES / "build_stamp"
# Keys only a stamped hook_block carries (#3220). The dual-parser check drops
# them before comparing, so an additive stamp is not read as an altered event.
BUILD_STAMP_KEYS = ("plugin", "version")


def test_hook_block_carries_build_stamp_from_wrapper_path():
    """#3220: the plugin and version that ran come from the cache path in the
    harness wrapper. Unstamped wrappers and non-hook errors carry neither key.
    """
    events = run_parser(BUILD_STAMP_FIXTURE)
    stamped = [
        (e["plugin"], e["version"]) for e in events if "plugin" in e or "version" in e
    ]
    assert stamped == [
        ("hooks-plugin", "2.15.2"),
        ("hooks-plugin", "2.15.2"),
        ("hooks-plugin", "2.15.2"),
        ("hooks-plugin", "2.15.5"),
        ("git-plugin", "1.40.0"),
    ], stamped
    # "[command hook 6]" names no command path: a hook block, but unstamped.
    blocks = [e for e in events if e["kind"] == "hook_block"]
    assert len(blocks) == 6, [e["signature"] for e in events]
    # A tool error that merely prints a cache path is not a build stamp.
    errors = [e for e in events if e["kind"] == "tool_error"]
    assert errors and all("version" not in e for e in errors), errors
    # The stamp does not move the signature: classification is unchanged.
    assert {e["signature"] for e in blocks[:4]} == {
        "hook:bash-antipatterns:git-chain"
    }, blocks[:4]


def test_build_stamp_reads_windows_separators():
    """The wrapper path uses the host separator; a Windows install has '\\'."""
    mod = _parser_module()
    ev = (
        "PreToolUse:Bash hook error: [bash C:\\Users\\x\\.claude\\plugins\\cache"
        "\\laurigates-claude-plugins\\hooks-plugin\\2.15.5\\hooks\\bash-safety.sh]: x"
    )
    assert mod.build_stamp(ev) == ("hooks-plugin", "2.15.5"), mod.build_stamp(ev)
    assert mod.build_stamp("[bash ${CLAUDE_PLUGIN_ROOT}/hooks/x.sh]") is None


def test_build_stamp_ignores_cache_path_quoted_in_hook_message():
    """The stamp comes from the wrapper bracket only. A "[command hook N]"
    wrapper names no path, so a hook message that quotes a plugin-cache hooks
    path (e.g. echoing a blocked command) must stay unstamped: that version
    never ran the hook.
    """
    mod = _parser_module()
    quoted = (
        "PreToolUse:Bash hook error: [command hook 6]: Blocked: cat "
        "/Users/x/.claude/plugins/cache/mk/hooks-plugin/2.15.2/hooks/a.sh"
    )
    assert mod.build_stamp(quoted) is None, mod.build_stamp(quoted)
    # A stamped wrapper still wins over a different path quoted after it.
    both = (
        "PreToolUse:Bash hook error: [bash /h/.claude/plugins/cache/mk/"
        "hooks-plugin/2.15.5/hooks/bash-safety.sh]: Blocked: cat /h/.claude/"
        "plugins/cache/mk/hooks-plugin/2.15.2/hooks/a.sh"
    )
    assert mod.build_stamp(both) == ("hooks-plugin", "2.15.5"), mod.build_stamp(both)
    # A bare "blocked by a hook" body has no wrapper at all.
    bare = (
        "blocked by a hook: see ~/.claude/plugins/cache/mk/git-plugin/1.40.0/hooks/x.sh"
    )
    assert mod.build_stamp(bare) is None, mod.build_stamp(bare)

    # End to end: the same block through the parser is a hook_block without
    # the plugin/version keys.
    record = json.loads((BUILD_STAMP_FIXTURE / "t.jsonl").read_text().splitlines()[11])
    assert "[command hook 6]" in record["message"]["content"][0]["content"]
    record["message"]["content"][0]["content"] = quoted
    record["toolUseResult"] = "Error: " + quoted
    use = json.loads((BUILD_STAMP_FIXTURE / "t.jsonl").read_text().splitlines()[10])
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / "t.jsonl").write_text(
            json.dumps(use) + "\n" + json.dumps(record) + "\n"
        )
        events = run_parser(Path(tmp))
    blocks = [e for e in events if e["kind"] == "hook_block"]
    assert len(blocks) == 1, events
    assert "plugin" not in blocks[0] and "version" not in blocks[0], blocks[0]


def test_build_stamp_reads_version_marker_in_unstamped_block():
    """#3532: a "[command hook N]" wrapper names no path, so a blocking hook
    appends "[<plugin>@<version>]" (hooks/lib/hook-block.sh) to its message.
    The marker stamps the block; a wrapper path still wins over it.
    """
    mod = _parser_module()
    prefix = "PreToolUse:Bash hook error: [command hook 6]: "
    marked = prefix + "BLOCKED: no.\n[hooks-plugin@2.25.1]"
    assert mod.build_stamp(marked) == ("hooks-plugin", "2.25.1"), mod.build_stamp(
        marked
    )
    pre = prefix + "BLOCKED: no.\n[git-plugin@1.40.0-rc.1]"
    assert mod.build_stamp(pre) == ("git-plugin", "1.40.0-rc.1"), mod.build_stamp(pre)
    # The marker ends the message; one quoted earlier (in the blocked command)
    # is not the build that ran.
    quoted = prefix + "Blocked: echo [git-plugin@1.0.0]\n[hooks-plugin@2.25.1]"
    assert mod.build_stamp(quoted) == ("hooks-plugin", "2.25.1"), mod.build_stamp(
        quoted
    )
    # A wrapper path wins over a marker in the message.
    both = (
        "PreToolUse:Bash hook error: [bash /h/.claude/plugins/cache/mk/"
        "hooks-plugin/2.15.5/hooks/bash-safety.sh]: BLOCKED.\n[hooks-plugin@2.25.1]"
    )
    assert mod.build_stamp(both) == ("hooks-plugin", "2.15.5"), mod.build_stamp(both)
    # Not a <name>-plugin@<semver> shape: no stamp.
    for body in (
        "BLOCKED.\n[foo@bar]",
        "BLOCKED.\n[foo@1.2.3]",
        "BLOCKED.\n[hooks-plugin@unknown]",
        "BLOCKED.\n[hooks-plugin@1.2]",
        "BLOCKED.\nuser@host [hooks-plugin@1.2.3x]",
    ):
        assert mod.build_stamp(prefix + body) is None, (
            body,
            mod.build_stamp(prefix + body),
        )
    # A block without the "[...]" wrapper (worktree-location-guard's shape), and
    # one whose message line is followed directly by the marker.
    for body in ("WORKTREE LOCATION: no.", "BLOCKED:"):
        bare = f"PreToolUse:Bash hook error: {body}\n[hooks-plugin@2.25.1]"
        assert mod.build_stamp(bare) == ("hooks-plugin", "2.25.1"), bare
    # A quoted marker is no stamp when the hook's own is @unknown or absent.
    for tail in ("\n[hooks-plugin@unknown]", ""):
        body = prefix + "Blocked: echo [git-plugin@1.0.0]" + tail
        assert mod.build_stamp(body) is None, (body, mod.build_stamp(body))
    # No harness prefix: a marker alone is not a hook block's stamp.
    assert mod.build_stamp("BLOCKED.\n[hooks-plugin@2.25.1]") is None


def test_version_marker_stamps_block_end_to_end():
    """#3532: through the parser, a "[command hook N]" block carrying the
    marker gains the plugin/version keys; its signature is unchanged.
    """
    lines = (BUILD_STAMP_FIXTURE / "t.jsonl").read_text().splitlines()
    record = json.loads(lines[11])
    original = record["message"]["content"][0]["content"]
    assert "[command hook 6]" in original
    marked = original + "\n[hooks-plugin@2.25.1]"
    record["message"]["content"][0]["content"] = marked
    record["toolUseResult"] = "Error: " + marked
    use = json.loads(lines[10])
    mod = _parser_module()
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / "t.jsonl").write_text(
            json.dumps(use) + "\n" + json.dumps(record) + "\n"
        )
        events = run_parser(Path(tmp))
    blocks = [e for e in events if e["kind"] == "hook_block"]
    assert len(blocks) == 1, events
    assert (blocks[0]["plugin"], blocks[0]["version"]) == ("hooks-plugin", "2.25.1"), (
        blocks[0]
    )
    assert blocks[0]["signature"] == mod.canonical_signature(
        "hook_block", blocks[0]["tool"], original
    ), blocks[0]


def test_sed_unresolved_and_awk_crash_have_own_signatures():
    """2026-W45: 34 `hook:bash-antipatterns:other` events were two shapes --
    24 `awk: towc: multibyte conversion failure` crashes of the hook itself
    (#3313) and 10 `sed -i` blocks naming an unresolved operand. Each gets its
    own key; the unmatched control stays in `:other`.
    """
    prefix = (
        "PreToolUse:Bash hook error: "
        "[bash ${CLAUDE_PLUGIN_ROOT}/hooks/bash-antipatterns.sh]: "
    )
    mod = _parser_module()
    cases = {
        "the 'sed -i' operand '$f' could not be resolved to a file.": "sed-unresolved",
        "awk: towc: multibyte conversion failure on: 'x'": "awk-multibyte-crash",
        "REMINDER: 'some-future-antipattern' is not recognized.": "other",
    }
    for body, detector in cases.items():
        sig = mod.canonical_signature("hook_block", "Bash", prefix + body)
        assert sig == f"hook:bash-antipatterns:{detector}", (body, sig)


def test_unstamped_command_hook_wrapper_still_classifies():
    """2026-W46: from Claude Code 2.1.317 the harness labels plugin hook output
    "[command hook N]" with no script path, and 175 of 303 hook blocks fell to
    `hook:unclassified`. Blocks whose prose only bash-antipatterns/bash-safety
    emit must keep their detector keys; unrelated prose stays unclassified.
    """
    prefix = "PreToolUse:Bash hook error: [command hook 10]: "
    mod = _parser_module()
    cases = {
        "REMINDER: Chaining git commands with '&&' can cause index.lock races.": "hook:bash-antipatterns:git-chain",
        "BLOCKED: 'cat file.md' -> use Read(file_path=...)": "hook:bash-antipatterns:cat-head-tail",
        "REMINDER: Use the Edit tool instead of 'sed -i'.": "hook:bash-antipatterns:sed-inplace",
        # 2026-W52: 3 of the 4 unclassified hook blocks.
        "REMINDER: Parsing test output with grep chains is fragile. Better alternatives:": "hook:bash-antipatterns:test-grep-chain",
        # 2026-W53: 7 of the 14 unclassified hook blocks.
        "REMINDER: Use HEREDOC directly in git commit:\n\ngit commit -m \"$(cat <<'EOF'\ntype(scope): description\n": "hook:bash-antipatterns:commit-heredoc",
        # cat-write has no detector key: unstamped, it must still reach `:other`.
        "REMINDER: Use the Write tool instead of 'cat > file' to create files. The Write tool is the proper way to write file contents.": "hook:bash-antipatterns:other",
        "Some unrelated hook said no.": "hook:unclassified",
    }
    for body, expected in cases.items():
        sig = mod.canonical_signature("hook_block", "Bash", prefix + body)
        assert sig == expected, (body, sig)


def test_external_pr_merge_guard_block_has_own_signature():
    """2026-W43: `external-pr-merge-guard.sh` denials ("Refusing to merge …")
    had no needle, so they fell through to `hook:unclassified` -- 13 of the
    18 unclassified hook_block events that week. They must now cluster under
    their own key. Matching is case-folded, so the capitalised prose matches.
    """
    evidence = (
        "PreToolUse:Bash hook error: [bash ${CLAUDE_PLUGIN_ROOT}/hooks/"
        "external-pr-merge-guard.sh]: Refusing to merge laurigates/x#1: "
        "the PR author is not you or a bot."
    )
    sig = _parser_module().canonical_signature("hook_block", "Bash", evidence)
    assert sig == "hook:external-pr-merge-guard", sig


def test_harness_worktree_edit_guard_has_own_signature():
    """2026-W48: the Claude Code binary's Edit/Write worktree guard carries no
    [bash …] or [command hook N] wrapper, so it fell through to
    `hook:unclassified` -- 20 of the 48 unclassified hook_block events that
    week. It must cluster under its own key, split by target kind.
    """
    p = _parser_module()
    base = (
        "PreToolUse:Edit hook error: This session is running in an isolated git "
        "worktree at `$HOME/repos/.claude/worktrees/x`, but "
        "`$HOME/repos/laurigates/r/f.sh` is in the base repo checkout. Edits "
        "there do not land on this session's branch"
    )
    other = (
        "PreToolUse:Write hook error: This session is running in an isolated git "
        "worktree at `$HOME/repos/.claude/worktrees/x`, but "
        "`$HOME/repos/.claude/worktrees/y/j` belongs to a different worktree."
    )
    assert p.canonical_signature("hook_block", "Edit", base) == (
        "hook:harness-worktree-guard:base-repo"
    )
    assert p.canonical_signature("hook_block", "Write", other) == (
        "hook:harness-worktree-guard:other-worktree"
    )


# Hook message prefixes keyed by `canonical_signature` once the harness stopped
# naming the script (#3532). Each entry: (hook source, a block message as the
# hook emits it, the expected signature). The message's leading text is what
# the needle reads, so the tripwire below checks that it is still in the hook.
UNSTAMPED_MESSAGE_KEYS = (
    (
        "plugins/hooks-plugin/hooks/secret-protection.sh",
        "BLOCKED: Command accesses a sensitive file matching '\\.env\\b' (matched: 'x').",
        "hook:secret-protection",
    ),
    (
        "plugins/hooks-plugin/hooks/secret-protection.sh",
        "BLOCKED: Command may expose secret environment variables.",
        "hook:secret-protection",
    ),
    (
        "plugins/hooks-plugin/hooks/secret-protection.sh",
        "BLOCKED: Dumping the full environment may expose secrets.",
        "hook:secret-protection",
    ),
    (
        "plugins/hooks-plugin/hooks/secret-protection.sh",
        "BLOCKED: Access to .env file 'a/.env' denied. These files contain secrets.",
        "hook:secret-protection",
    ),
    (
        "plugins/hooks-plugin/hooks/secret-protection.sh",
        "BLOCKED: Access to SSH key/config '~/.ssh/id' denied.",
        "hook:secret-protection",
    ),
    (
        "plugins/hooks-plugin/hooks/secret-protection.sh",
        "BLOCKED: Access to cloud credentials '~/.aws/credentials' denied.",
        "hook:secret-protection",
    ),
    (
        "plugins/hooks-plugin/hooks/secret-protection.sh",
        "BLOCKED: Access to credential file '~/.netrc' denied.",
        "hook:secret-protection",
    ),
    (
        "plugins/hooks-plugin/hooks/secret-protection.sh",
        "BLOCKED: Access to private key file 'k.pem' denied.",
        "hook:secret-protection",
    ),
    (
        "plugins/hooks-plugin/hooks/worktree-location-guard.sh",
        "WORKTREE LOCATION: '../wt' resolves to /x, outside /repo/.claude/worktrees.",
        "hook:worktree-location-guard",
    ),
    (
        "plugins/git-plugin/hooks/validate-pr-issue-links.sh",
        "PR ISSUE LINKING: PR body is missing issue closing keywords.",
        "hook:pr-issue-linking",
    ),
    (
        "plugins/hooks-plugin/hooks/external-pr-merge-guard.sh",
        "Refusing this GraphQL call: its query is a shell variable or command substitution.",
        "hook:external-pr-merge-guard",
    ),
    (
        # 2026-W52: 1 of the 4 unclassified hook blocks.
        "plugins/hooks-plugin/hooks/external-pr-merge-guard.sh",
        "Refusing this command: a shell reads its script from a pipe (… | bash), so this hook cannot see whether — or what — it merges.",
        "hook:external-pr-merge-guard",
    ),
    (
        "plugins/terraform-plugin/hooks/validate-terraform-apply.sh",
        "TERRAFORM SAFETY: Run 'terraform plan' before 'terraform apply'.",
        "hook:terraform-apply",
    ),
    (
        "plugins/terraform-plugin/hooks/terraform-lock-pipe-guard.sh",
        "TERRAFORM STATE LOCK: 'terraform plan' piped into an early-closing reader (head).",
        "hook:terraform-state-lock",
    ),
    (
        "plugins/kubernetes-plugin/hooks/validate-kubectl-context.sh",
        "KUBECTL SAFETY: Missing --context flag.",
        "hook:kube-context",
    ),
    (
        "plugins/kubernetes-plugin/hooks/validate-kubectl-context.sh",
        "HELM SAFETY: Missing --kube-context flag.",
        "hook:kube-context",
    ),
    (
        "plugins/kubernetes-plugin/hooks/validate-kubectl-context.sh",
        "SKAFFOLD SAFETY: Missing --kube-context flag.",
        "hook:kube-context",
    ),
)


def test_unstamped_hook_blocks_key_by_message_text():
    """#3532: after #3531, 33 of 356 hook blocks in 2026-W47 were still
    `hook:unclassified`: secret-protection, kubectl/helm context safety,
    worktree-location-guard and others whose messages carry no script name
    under the "[command hook N]" wrapper. Each must key by its own message
    text, under all three wrapper shapes: "[command hook N]", the older
    "[bash .../<hook>.sh]", and the bracketless "PreToolUse:Bash hook error:"
    that worktree-location-guard output arrives in.
    """
    p = _parser_module()
    wrappers = (
        "PreToolUse:Bash hook error: [command hook 20]: ",
        "PreToolUse:Bash hook error: [bash /x/hooks/some-hook.sh]: ",
        "PreToolUse:Bash hook error: ",
    )
    for _src, message, expected in UNSTAMPED_MESSAGE_KEYS:
        for wrapper in wrappers:
            sig = p.canonical_signature("hook_block", "Bash", wrapper + message)
            assert sig == expected, (wrapper + message, sig)
    # Control: an unrelated message under the same wrapper stays unclassified.
    sig = p.canonical_signature(
        "hook_block", "Bash", "PreToolUse:Bash hook error: [command hook 3]: no."
    )
    assert sig == "hook:unclassified", sig


def test_unstamped_message_keys_match_deployed_hooks():
    """Tripwire for the parser's message-key table: every needle must still
    occur in the hook that emits it, so rewording a hook message fails here
    instead of silently refilling `hook:unclassified`.
    """
    p = _parser_module()
    sources = {src for src, _m, _e in UNSTAMPED_MESSAGE_KEYS}
    text = "\n".join(
        (REPO_ROOT / src).read_text(encoding="utf-8").lower() for src in sources
    )
    assert p._HOOK_MESSAGE_KEYS, "parser has no message-key table"
    for needle, _sig in p._HOOK_MESSAGE_KEYS:
        assert needle in text, needle


def test_stop_hook_feedback_emits_one_event_per_record():
    """Issue #2659: a Stop-hook block reaches the transcript as an isMeta user
    record (`Stop hook feedback:\\n<reason>`), not a tool_result, so the parser
    never enumerated it. Every such record must now yield one
    `stop_hook_feedback` event keyed on the emitting hook.
    """
    expected = [sig for sig, _body in _stop_generator().stop_bodies()]
    events = [e for e in run_parser(STOP_FIXTURE) if e["kind"] == "stop_hook_feedback"]
    got = [e["signature"] for e in events]
    assert got == expected, (
        f"stop signatures drifted:\n  got      {got}\n  expected {expected}"
    )

    # The four hooks the issue names, plus the auto-checkpoint discriminator
    # #2652's numeric gate is scored on.
    for sig in (
        "stop:git-stash-reminder:auto-checkpoint",
        "stop:task-completeness",
        "stop:no-calendar-estimates",
        "stop:session-end-nudge",
    ):
        assert sig in got, f"{sig} not emitted"

    for ev in events:
        assert ev["tool"] == "-", ev
        assert ev["evidence"], f"empty evidence for {ev['signature']}"
        assert not ev["evidence"].startswith("Stop hook feedback"), (
            "the harness prefix carries no information; evidence must start at the reason"
        )
    # A prompt-type hook renders as `[<prompt>]: <reason>`; the evidence is the
    # reason, not 700 characters of the hook's own prompt.
    [sub] = [e for e in events if e["signature"] == "stop:subagent-output-check"]
    assert sub["evidence"].startswith("The output verifies"), sub["evidence"][:120]


def test_stop_fixture_matches_deployed_hooks():
    """The fixture must carry the reasons the hooks actually ship.

    Regenerate with
    `python3 plugins/feedback-plugin/scripts/tests/fixtures/stop_hook_feedback/generate.py`.
    """
    regenerated = [json.loads(line) for line in _stop_generator().build_lines()]
    committed = [
        json.loads(line)
        for line in (STOP_FIXTURE / "t.jsonl").read_text(encoding="utf-8").splitlines()
        if line.strip()
    ]
    assert committed == regenerated, (
        "stop_hook_feedback fixture drifted from the deployed Stop hooks; "
        "regenerate it from the hook sources"
    )
    # Non-vacuity: the fixture exercises every deployed reason, not a subset.
    assert len(regenerated) >= 12, len(regenerated)


def test_meta_record_is_not_a_user_prompt():
    """is_user_prompt() must reject harness-injected isMeta records.

    Before #2659 a Stop-hook feedback record counted as the user's latest
    prompt, so `last_user_prompt` carried hook prose into classify_plan_mode().
    """
    mod = _parser_module()
    meta = {
        "type": "user",
        "isMeta": True,
        "message": {"content": "Stop hook feedback:\nAddress or remove them."},
    }
    assert mod.is_user_prompt(meta) is False
    # Guard integrity: the same record without the flag is still a prompt, so
    # the assertion above is about isMeta and not a parser that rejects all.
    plain = {k: v for k, v in meta.items() if k != "isMeta"}
    assert mod.is_user_prompt(plain) is True


def test_meta_hook_record_does_not_pollute_plan_mode_classification():
    """A Q&A prompt followed by hook feedback containing an edit verb
    ("remove") must still classify a later plan-mode entry as Q&A friction.
    The hook prose is not what the user asked.
    """
    events = run_parser(POLLUTION_FIXTURE)
    kinds = [e["kind"] for e in events]
    assert kinds.count("plan_mode") == 1, f"expected one plan_mode event, got {kinds}"
    assert kinds.count("stop_hook_feedback") == 1, kinds


def test_non_stop_hook_prefixes_are_surfaced_not_dropped():
    """Any `<Event> hook feedback|error:` meta record the classifier has no
    branch for is emitted as `hook_feedback`, so an unknown record class shows
    up in the report instead of silently vanishing (the #2659 failure mode).
    """
    events = run_parser(META_FIXTURE)
    sigs = sorted(e["signature"] for e in events)
    assert sigs == [
        "hook-error:stop",
        "hook-feedback:posttooluse",
        "stop:task-completeness",
    ], sigs
    for ev in events:
        assert ev["kind"] in META_KINDS, ev


def _list_prefixes(fixture_dir: Path) -> str:
    return subprocess.run(
        [
            sys.executable,
            str(PARSER),
            "--root",
            str(fixture_dir),
            "--since",
            "3650d",
            "--list-prefixes",
        ],
        capture_output=True,
        text=True,
        check=True,
    ).stdout


def test_list_prefixes_flags_prefixes_without_a_dedicated_branch():
    """The class sweep: every `<Event> hook feedback|error:` prefix observed in
    isMeta records is reported with the branch that handles it. `generic`
    means "surfaced, but nobody keyed it" and raises STATUS=WARN.
    """
    out = _list_prefixes(META_FIXTURE)
    lines = out.splitlines()
    assert "PREFIX=PostToolUse hook feedback COUNT=1 HANDLED=generic" in lines, out
    assert "PREFIX=Stop hook error COUNT=1 HANDLED=generic" in lines, out
    assert "PREFIX=Stop hook feedback COUNT=1 HANDLED=classified" in lines, out
    assert "STATUS=WARN" in lines and "ISSUE_COUNT=2" in lines, out

    # Guard integrity: over the deployed-hook fixture every prefix has a
    # dedicated branch, so a sweep that always warned would fail here.
    clean = _list_prefixes(STOP_FIXTURE).splitlines()
    assert "PREFIX=Stop hook feedback COUNT=12 HANDLED=classified" in clean, clean
    assert "STATUS=OK" in clean and "ISSUE_COUNT=0" in clean, clean
    # ...while a Stop reason no needle matches is still counted, not hidden.
    assert "STOP_UNCLASSIFIED=1" in clean, clean


def test_dual_parser_stop_feedback_is_purely_additive():
    """The issue's identical-input criterion: old and new parser over the SAME
    fixtures. Every event the baseline emits must survive unaltered, and
    the only new events may be the meta hook-record kinds.

    `meta_prompt_pollution` is excluded by design: it pins the one intended
    non-additive change (a plan_mode event the polluted prompt used to hide),
    asserted by test_meta_hook_record_does_not_pollute_plan_mode_classification.
    `classifier_denial` is excluded the same way: its denials intentionally
    move bucket (#3365), asserted by
    test_dual_parser_classifier_split_moves_only_denials.
    """
    base_ref = os.environ.get("FRICTION_DUAL_PARSER_BASE", "origin/main")
    show = subprocess.run(
        [
            "git",
            "-C",
            str(REPO_ROOT),
            "show",
            f"{base_ref}:{PARSER.relative_to(REPO_ROOT)}",
        ],
        capture_output=True,
        text=True,
    )
    if show.returncode != 0:
        print(
            f"  SKIP dual-parser check: `git show {base_ref}:...` failed ({show.stderr.strip()[:120]})"
        )
        return

    dirs = sorted(
        d
        for d in FIXTURES.iterdir()
        if d.is_dir()
        and (d / "t.jsonl").exists()
        and d not in (POLLUTION_FIXTURE, CLASSIFIER_FIXTURE)
    )
    old_all: list[dict] = []
    extras: list[dict] = []
    with tempfile.TemporaryDirectory() as tmp:
        baseline = Path(tmp) / "friction_parse_base.py"
        baseline.write_text(show.stdout, encoding="utf-8")
        for d in dirs:
            # Build stamps (#3220) are additive keys on hook blocks; drop them
            # from both sides so the comparison stays about kind/signature/
            # evidence, whichever side of that merge the baseline is on.
            # Evidence is compared redacted, and by its first half: a stricter
            # redaction shortens the text, so the two sides end at other places.
            def comparable(events: list[dict]) -> list[dict]:
                return [
                    {
                        k: _parser_module().redact(v)[:600] if k == "evidence" else v
                        for k, v in e.items()
                        if k not in BUILD_STAMP_KEYS
                    }
                    for e in events
                ]

            old = comparable(_run_parser_at(baseline, d))
            new = comparable(run_parser(d))
            remaining = [json.dumps(e, sort_keys=True) for e in new]
            for ev in old:
                key = json.dumps(ev, sort_keys=True)
                if key not in remaining:
                    # The #2788 split's re-bucket: same event, detector key.
                    moved = [
                        k
                        for k in remaining
                        if _bash_safety_rebucket(ev, json.loads(k))
                        and json.loads(k)["ts"] == ev["ts"]
                    ]
                    if moved:
                        remaining.remove(moved[0])
                        continue
                assert key in remaining, (
                    f"{d.name}: baseline event lost or altered: {key[:200]}"
                )
                remaining.remove(key)
            extras.extend(json.loads(k) for k in remaining)
            old_all.extend(old)

    assert old_all, "baseline produced no events -- harness broken, not a clean run"
    illegal = [e for e in extras if e["kind"] not in META_KINDS]
    assert not illegal, f"new non-meta events appeared: {illegal[:3]}"

    unrelated = {e["signature"] for e in old_all}
    assert len(unrelated) >= 4, (
        f"too few control signatures to make the check meaningful: {unrelated}"
    )

    # Two regimes, read off the BASELINE's own output (the baseline moves on
    # merge): pre-merge it knows no meta records and every one is new;
    # post-merge it emits them too and nothing may be new.
    if any(e["kind"] in META_KINDS for e in old_all):
        assert not extras, (
            f"baseline already parses meta records, yet {len(extras)} events are new"
        )
    else:
        assert len(extras) == 15, (
            f"expected 12 + 3 meta hook events to be new, saw {len(extras)}"
        )


# Synthetic secrets, assembled at run time so that no scanner sees a literal.
GH_TOKEN_40 = "ghp" + "_" + "a1B2" * 9
GIT_SHA = "0123456789abcdef0123456789abcdef01234567"


def test_redact_cuts_tokens_and_keeps_git_shas():
    """#4284: runs of 32 to 40 characters, a classic GitHub token among them,
    used to come back unchanged."""
    redact = _parser_module().redact
    assert len(GH_TOKEN_40) == 40 and len(GIT_SHA) == 40
    for secret in (
        GH_TOKEN_40,
        "AKIA" + "Q7" * 8,  # 20 characters: only the prefix gives it away
        "sk-" + "ant-" + "x9" * 10,
        "github" + "_pat_" + "Z8" * 11,
        "AIza" + "Sy4" * 7,
        "k3Yz" * 8,  # 32 characters, no known prefix
        "K3YZ" * 10,  # 40 characters, not hex
    ):
        for text in (f"token={secret} end", f'"{secret}"', f"x_{secret}"):
            out = redact(text)
            assert secret not in out and secret[8:] not in out, out
            assert "…" in out, out
    for kept in (
        f"commit {GIT_SHA} on main",
        "sk-learn and hf_hub are names",
        "task-runner-with-a-plain-name",
    ):
        assert redact(kept) == kept, redact(kept)
    once = redact(f"{GH_TOKEN_40} {GIT_SHA}")
    assert redact(once) == once


def _with_gitleaks(script: str | None, evidence: str) -> tuple[str, str]:
    """redact_events() with PATH holding only ``script`` as gitleaks (None: no
    gitleaks). Returns (redacted evidence, redactor)."""
    mod = _parser_module()
    events = [{"evidence": evidence}]
    old = os.environ["PATH"]
    with tempfile.TemporaryDirectory() as tmp:
        if script is not None:
            exe = Path(tmp) / "gitleaks"
            exe.write_text(f"#!{sys.executable}\n{script}", encoding="utf-8")
            exe.chmod(0o755)
        os.environ["PATH"] = tmp
        try:
            used = mod.redact_events(events)
        finally:
            os.environ["PATH"] = old
    return events[0]["evidence"], used


LONG_NAME = "test_evidence_budget_reaches_hook_tail"  # 38 characters


def test_gitleaks_findings_are_cut_and_names_stay_readable():
    """A secret only gitleaks recognises goes; a 38-character name stays."""
    assert 32 <= len(LONG_NAME) <= 40
    report = (
        "import json, sys\nsys.stdin.read()\n"
        "print(json.dumps([{'Secret': 'hunter2-hunter2'}]))\n"
    )
    out, used = _with_gitleaks(
        report, f"password=hunter2-hunter2 in {LONG_NAME} with {GH_TOKEN_40}"
    )
    assert used == "gitleaks"
    assert "hunter2" not in out and GH_TOKEN_40[6:] not in out, out
    assert LONG_NAME in out, out
    out, _ = _with_gitleaks("print('[]')\n", "q7" * 25)
    assert out == "q7q7q7…", out


def test_missing_or_failing_gitleaks_redacts_strictly():
    for script in (None, "raise SystemExit(2)\n", "print('not json')\n"):
        out, used = _with_gitleaks(script, f"{LONG_NAME} {GIT_SHA}")
        assert used == "patterns", script
        assert LONG_NAME not in out and GIT_SHA in out, out


def test_installed_gitleaks_accepts_the_flags():
    """The stubs above accept any flag; the real binary does not."""
    mod = _parser_module()
    if shutil.which("gitleaks") is None:
        print("  SKIP: gitleaks is not installed")
        return
    token = "ghp" + "_" + "Zx9Kq2Lw7R" + "t4Vb8Nm3Hs" + "6Jd1Fg5Pc0YaUeIo"
    assert mod.gitleaks_secrets(f"see {token} end") == [token]
    assert mod.gitleaks_secrets(f"see {LONG_NAME} end") == []


def test_token_at_the_evidence_limit_is_redacted():
    """Truncating first left the head of the token, too short to recognise."""
    for visible in (12, 20, 36):
        pad = "x " * ((1200 - visible) // 2)
        rows = [
            {
                "type": "user",
                "timestamp": "2026-12-31T00:00:00Z",
                "message": {"role": "user", "content": []},
                "toolUseResult": {"is_error": True, "content": pad + GH_TOKEN_40},
            },
            {
                "type": "user",
                "timestamp": "2026-12-31T00:00:01Z",
                "message": {
                    "role": "user",
                    "content": [
                        {
                            "type": "tool_result",
                            "tool_use_id": "t1",
                            "is_error": True,
                            "content": pad + GH_TOKEN_40,
                        }
                    ],
                },
                "toolUseResult": "Error",
            },
        ]
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "t.jsonl").write_text(
                "".join(json.dumps(r) + "\n" for r in rows), encoding="utf-8"
            )
            events = run_parser(Path(tmp))
        assert len(events) == 2, events
        for ev in events:
            assert GH_TOKEN_40[:8] not in ev["evidence"], ev["evidence"][-60:]
            assert len(ev["evidence"]) <= 1200


def main() -> int:
    tests = [
        fn
        for name, fn in globals().items()
        if name.startswith("test_") and callable(fn)
    ]
    failed = 0
    for fn in tests:
        try:
            fn()
            print(f"PASS {fn.__name__}")
        except AssertionError as err:
            failed += 1
            print(f"FAIL {fn.__name__}: {err}")
        except Exception as err:  # a crash in one test must not hide the rest
            failed += 1
            print(f"FAIL {fn.__name__}: {type(err).__name__}: {err}")
    if failed:
        print(f"\n{failed}/{len(tests)} test(s) failed")
        return 1
    print(f"\n{len(tests)}/{len(tests)} test(s) passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
