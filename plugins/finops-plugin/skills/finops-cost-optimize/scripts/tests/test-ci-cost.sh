#!/usr/bin/env bash
# Unit tests for ci_cost.py's pure functions: per-job billing rounding, the
# self-hosted and skipped exemptions, static workflow-file flags, the unit
# partition, and the `check` coverage verdict. No network.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmp="$(mktemp -d)"
if [ -z "$tmp" ] || [ ! -d "$tmp" ]; then echo "mktemp failed" >&2; exit 1; fi
trap 'rm -rf "$tmp"' EXIT

python3 - "$here/../ci_cost.py" "$tmp" <<'PY'
import importlib.util, json, os, subprocess, sys
path, tmp = sys.argv[1], sys.argv[2]
spec = importlib.util.spec_from_file_location("ci_cost", path)
mod = importlib.util.module_from_spec(spec)
sys.modules["ci_cost"] = mod
spec.loader.exec_module(mod)

fails = 0
def check(name, got, want):
    global fails
    ok = got == want
    print(f"{'PASS' if ok else 'FAIL'} {name}" + ("" if ok else f": got {got!r}, want {want!r}"))
    fails += not ok

# billing: each job rounds up to a whole minute
job = lambda secs, concl="success", labels=("ubuntu-latest",): {"secs": secs, "conclusion": concl, "labels": list(labels)}
check("4s job bills 1 min", mod.billed_minutes(job(4)), 1)
check("61s job bills 2 min", mod.billed_minutes(job(61)), 2)
check("skipped job bills 0", mod.billed_minutes(job(30, "skipped")), 0)
check("self-hosted job bills 0", mod.billed_minutes(job(600, labels=("self-hosted", "Linux"))), 0)
check("job without timestamps bills 0", mod.billed_minutes(job(None)), 0)

wf = """on:
  pull_request:
    paths:
      - 'src/**'
  schedule:
    - cron: '0 3 * * *'
concurrency:
  group: x
  cancel-in-progress: true
jobs:
  a:
    runs-on: ubuntu-latest
    steps:
      - uses: example-owner/.github/.github/workflows/reusable-x.yml@main
      - uses: actions/checkout@v5
"""
f = mod.static_flags(wf)
check("paths filter seen", f["paths_filter"], True)
check("concurrency seen", f["concurrency"] and f["cancel_in_progress"], True)
check("cron extracted", f["crons"], ["0 3 * * *"])
check("runs-on extracted", f["runs_on"], ["ubuntu-latest"])
check("reusable call extracted", f["reusable_uses"], ["example-owner/.github/.github/workflows/reusable-x.yml"])
check("no docker", f["docker_build"], False)

rows = [{"repo": r, "key": f"{r}/.github/workflows/ci.yml", "est_billed_min_month": m}
        for r, m in [("big", 600), ("a", 100), ("b", 90), ("c", 0), ("d", 10)]]
u = mod.make_units(rows, 3)
check("heavy repo gets its own unit", u["units"][0]["repos"], ["big"])
check("every repo lands in exactly one unit", sorted(r for x in u["units"] for r in x["repos"]), ["a", "b", "big", "c", "d"])
check("unit count within cap", len(u["units"]) <= 3, True)

# check: a covered row passes, an uncovered row above the floor is listed
os.makedirs(f"{tmp}/findings")
json.dump({"rows": rows}, open(f"{tmp}/summary.json", "w"))
json.dump({"findings": [{"workflow_key": "big/.github/workflows/ci.yml"}], "reviewed_no_change": [{"workflow_key": "a/.github/workflows/ci.yml"}]}, open(f"{tmp}/findings/u1.json", "w"))
out = subprocess.run([sys.executable, path, "check", "--scratch", tmp, "--min-monthly", "50"], capture_output=True, text=True).stdout
check("check lists the uncovered row", "UNCOVERED b/.github/workflows/ci.yml" in out, True)
check("check ignores rows under the floor", "d/.github" in out, False)
check("check reports GAPS", out.strip().splitlines()[-1].startswith("STATUS=GAPS uncovered=1"), True)
# check: a findings file that is not an object with list fields is unreadable, not a crash
json.dump([{"workflow_key": "b/.github/workflows/ci.yml"}], open(f"{tmp}/findings/u2.json", "w"))
json.dump({"findings": None, "reviewed_no_change": []}, open(f"{tmp}/findings/u3.json", "w"))
r = subprocess.run([sys.executable, path, "check", "--scratch", tmp, "--min-monthly", "50"], capture_output=True, text=True)
check("check survives malformed findings files", r.returncode, 0)
check("check counts malformed files as unreadable", r.stdout.strip().splitlines()[-1].endswith("unreadable=2"), True)

# run_jobs flattens every page of the jobs endpoint
mod.gh = lambda path, paginate=False, jq=None: [
    {"jobs": [{"name": "a", "conclusion": "success", "labels": [], "started_at": "2026-01-01T00:00:00Z", "completed_at": "2026-01-01T00:01:00Z"}]},
    {"jobs": [{"name": "b", "conclusion": "success", "labels": [], "started_at": "2026-01-01T00:00:00Z", "completed_at": "2026-01-01T00:02:00Z"}]},
]
check("run_jobs keeps jobs from every page", [j["name"] for j in mod.run_jobs("o", "r", 1)], ["a", "b"])

# a failed jobs fetch is reported, not stored as a zero-minute run
def boom(*a, **k): raise RuntimeError("HTTP 502")
mod.gh = boom
check("_safe_jobs reports a failed fetch", mod._safe_jobs("o", "r", 1), ([], "HTTP 502"))
sys.exit(1 if fails else 0)
PY
