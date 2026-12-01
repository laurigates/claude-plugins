#!/usr/bin/env python3
"""Score vibe_metrics.py output against rubric.json.

Usage: vibe_score.py [METRICS_FILE] [--rubric rubric.json] [--out scorecard.md]
Reads KEY=VALUE metrics from METRICS_FILE (default: stdin). Prints a markdown
scorecard: per-criterion value, points (0-2), both axis totals, their bands,
and the quadrant. Deterministic: same input, same output.
"""

import argparse
import json
import os
import sys

ap = argparse.ArgumentParser()
ap.add_argument("metrics", nargs="?")
ap.add_argument(
    "--rubric", default=os.path.join(os.path.dirname(__file__), "..", "rubric.json")
)
ap.add_argument("--out")
args = ap.parse_args()
rubric = json.load(open(args.rubric))
source = open(args.metrics) if args.metrics else sys.stdin
if args.out:
    sys.stdout = open(args.out, "w")
m = {}
for line in source:
    if "=" in line:
        k, v = line.strip().split("=", 1)
        try:
            m[k] = float(v)
        except ValueError:
            m[k] = v
# Derived composites.
if "CI_LINT_STRICT" in m:
    m["CI_GATES"] = m["CI_LINT_STRICT"] + m.get("CI_TEST", 0)
if "DEP_POLICY" in m:
    m["SUPPLY_CHAIN"] = m["DEP_POLICY"] + m.get("LOCKFILE", 0)
if m.get("TESTS", 0) == 0:
    for k in ("TEST_NO_ASSERT_PCT", "TEST_WEAK_ONLY_PCT"):
        m.pop(k, None)  # no tests: C2 scores 0, assertion criteria are n/a
history_na = m.get("POST_IMPORT_COMMITS", m.get("GIT_COMMITS", 0)) < 5
if history_na:
    # Fewer than 5 commits after any snapshot import: the history cannot speak.
    for k in (
        "NET_SRC_LINES_PER_DAY",
        "BIG_COMMIT_SHARE_PCT",
        "COMMITS_PER_ACTIVE_DAY",
    ):
        m.pop(k, None)


def points(c, v):
    lo, hi = c["lo"], c["hi"]
    rising = 0 if v <= lo else 1 if v <= hi else 2
    return rising if c["raises_axis"] == "high" else 2 - rising


def band(bands, x):
    return next(label for a, b, label in bands if a <= x < b)


print(
    f"Repo language: {m.get('LANG')}, production lines: {int(m.get('SRC_LINES', 0))}, "
    f"tests: {int(m.get('TESTS', 0))}, snapshot import: {'yes' if m.get('SNAPSHOT_IMPORT') else 'no'}"
    + (", history: n/a (under 5 commits after any import)" if history_na else "")
    + "\n"
)
ratios = {}
for axis in ("provenance", "control"):
    spec = rubric[axis]
    got = mx = 0
    print(
        f"### {axis.capitalize()}\n\n| ID | Metric | Value | Points |\n|---|---|---|---|"
    )
    for c in spec["criteria"]:
        # A plain criterion is an any_of with one member; the highest member scores.
        members = c.get("any_of") or [c]
        scored = [
            (points({**sub, "raises_axis": c["raises_axis"]}, m[sub["metric"]]), sub)
            for sub in members
            if sub["metric"] in m
        ]
        if not scored:
            print(f"| {c['id']} | {c['metric']} | n/a | – |")
            continue
        p, best = max(scored, key=lambda x: x[0])
        got += p
        mx += 2
        v = m[best["metric"]]
        label = c["metric"] if best is c else f"{c['metric']} ({best['metric']})"
        print(f"| {c['id']} | {label} | {int(v) if v == int(v) else v} | {p} |")
    r = got / mx if mx else 0
    ratios[axis] = r
    print(
        f"\n**{axis.capitalize()}: {got}/{mx} ({r:.0%}) — {band(spec['bands'], r)}**\n"
    )
pk = "high" if ratios["provenance"] >= 0.5 else "low"
ck = "high" if ratios["control"] >= 0.5 else "low"
print(f"**Quadrant: {rubric['quadrants'][f'{pk}-{ck}']}**")
