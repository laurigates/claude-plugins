#!/usr/bin/env python3
"""Deterministic substrate for ci-cost-optimize.workflow.js.

Gathers what a GitHub Actions cost review needs, so the agents spend their
tokens on judgement instead of on API calls:

    ci_cost.py prepare --scratch DIR --owner O --since YYYY-MM-DD --until YYYY-MM-DD
                       [--scope private|public|all] [--repos a,b] [--max-units N]
                       [--sample N] [--billing-months N] [--reusable-repo O/R]
    ci_cost.py check   --scratch DIR [--min-monthly MIN]

`prepare` writes under --scratch:
    billing.json          per repo x month x SKU: minutes, gross, net (one call per month;
                          the unparameterised endpoint returns a silent window)
    repos.json            every repo of the owner with visibility / archived / fork
    runners.json          self-hosted runners registered per in-scope repo
    reusable.json         the reusable workflows of --reusable-repo, with their inputs
    repos/<repo>/workflows/<file>   workflow files at the default branch (via the API)
    summary.json          one row per workflow: runs, events, conclusions, bot share,
                          sampled per-job durations and labels, billed-minute estimate,
                          static flags from the workflow file
    units.json            the analysis units the workflow fans out over (also on stdout)

Billed-minute estimates follow GitHub's rule: each job is rounded up to a whole
minute, skipped jobs and self-hosted jobs bill nothing. Per-workflow cost is
estimated from the latest --sample non-skipped runs and scaled by the run count;
it ranks workflows, it is not billing truth (billing.json is).

`check` reads findings/*.json written by the workflow's agents and prints one
UNCOVERED line per in-scope workflow (estimated monthly billed minutes >=
--min-monthly) that no finding names, then
`STATUS=COMPLETE|GAPS uncovered=N findings_files=N unreadable=N`. Exit 0 either
way; the STATUS line is the result. Stdlib only.
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import glob
import json
import math
import os
import re
import statistics
import subprocess
import sys
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor
from typing import Any

BOT_ACTORS = re.compile(
    r"(\[bot\]$|^renovate|^dependabot|^github-actions|^release-please)", re.I
)
HOSTED_LINUX = re.compile(r"^ubuntu-(latest|\d\d\.\d\d)(-arm)?$")
RUNS_CAP = 1000  # the runs API serves at most this many results per filtered query
HEAVY_SHARE = (
    0.25  # a repo with this share of the scope's estimated minutes gets its own unit
)
MIN_MONTHLY_DEFAULT = (
    30  # estimated billed min/month that puts a workflow in check's scope
)


def gh(path: str, paginate: bool = False, jq: str | None = None) -> Any:
    cmd = ["gh", "api", "-H", "Accept: application/vnd.github+json", path]
    if paginate:
        cmd.insert(2, "--paginate")
        cmd.insert(3, "--slurp")
    if jq:
        cmd += ["--jq", jq]
    p = subprocess.run(cmd, capture_output=True, text=True)
    if p.returncode != 0:
        raise RuntimeError(f"gh api {path}: {p.stderr.strip()[:300]}")
    return json.loads(p.stdout) if p.stdout.strip() else None


def parse_ts(s: str | None) -> dt.datetime | None:
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00")) if s else None


def write_json(path: str, obj) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(obj, f, indent=1, sort_keys=True)


# --- billing ----------------------------------------------------------------
def owner_kind(owner: str) -> str:
    return "orgs" if gh(f"users/{owner}")["type"] == "Organization" else "users"


def month_list(until: dt.date, n: int) -> list[tuple[int, int]]:
    y, m, out = until.year, until.month, []
    for _ in range(n):
        out.append((y, m))
        y, m = (y - 1, 12) if m == 1 else (y, m - 1)
    return list(reversed(out))


def gather_billing(owner: str, until: dt.date, months: int) -> dict:
    kind = owner_kind(owner)
    by_repo: dict = defaultdict(
        lambda: defaultdict(
            lambda: defaultdict(lambda: {"min": 0.0, "gross": 0.0, "net": 0.0})
        )
    )
    totals: dict = {}
    for y, m in month_list(until, months):
        data = gh(f"/{kind}/{owner}/settings/billing/usage?year={y}&month={m}") or {}
        key = f"{y}-{m:02d}"
        tot = {"min": 0.0, "gross": 0.0, "net": 0.0}
        for it in data.get("usageItems", []):
            if it.get("product") != "actions" or it.get("unitType") != "Minutes":
                continue
            cell = by_repo[it.get("repositoryName") or "?"][key][it["sku"]]
            cell["min"] += it["quantity"]
            cell["gross"] += it["grossAmount"]
            cell["net"] += it["netAmount"]
            for k, v in (
                ("min", it["quantity"]),
                ("gross", it["grossAmount"]),
                ("net", it["netAmount"]),
            ):
                tot[k] += v
        totals[key] = {k: round(v, 2) for k, v in tot.items()}
    return {"kind": kind, "months": totals, "repos": json.loads(json.dumps(by_repo))}


# --- per-repo gather --------------------------------------------------------
def list_runs(owner: str, repo: str, since: str, until: str) -> list[dict]:
    pages = (
        gh(
            f"repos/{owner}/{repo}/actions/runs?per_page=100&created={since}..{until}",
            paginate=True,
        )
        or []
    )
    keep = (
        "id",
        "workflow_id",
        "path",
        "event",
        "status",
        "conclusion",
        "head_branch",
        "run_started_at",
        "updated_at",
        "run_attempt",
    )
    runs = []
    for page in pages:
        for r in page.get("workflow_runs", []):
            row = {k: r.get(k) for k in keep}
            row["actor"] = (r.get("triggering_actor") or r.get("actor") or {}).get(
                "login"
            )
            runs.append(row)
    return runs


def run_jobs(owner: str, repo: str, run_id: int) -> list[dict]:
    pages = (
        gh(
            f"repos/{owner}/{repo}/actions/runs/{run_id}/jobs?per_page=100",
            paginate=True,
        )
        or []
    )
    out = []
    for j in (j for page in pages for j in page.get("jobs", [])):
        s, c = parse_ts(j.get("started_at")), parse_ts(j.get("completed_at"))
        secs = (c - s).total_seconds() if s and c else None
        out.append(
            {
                "name": j.get("name"),
                "conclusion": j.get("conclusion"),
                "labels": j.get("labels") or [],
                "runner": j.get("runner_name"),
                "secs": secs,
            }
        )
    return out


def billed_minutes(job: dict) -> int:
    if job["conclusion"] == "skipped" or job["secs"] is None or job["secs"] <= 0:
        return 0
    if "self-hosted" in [lbl.lower() for lbl in job["labels"]]:
        return 0
    return math.ceil(job["secs"] / 60)


STATIC_PATTERNS = {
    "paths_filter": r"^\s+paths(-ignore)?:",
    "branches_filter": r"^\s+branches(-ignore)?:",
    "concurrency": r"^\s*concurrency:",
    "cancel_in_progress": r"cancel-in-progress:\s*true",
    "timeout_minutes": r"timeout-minutes:",
    "schedule": r"^\s+schedule:",
    "workflow_dispatch": r"workflow_dispatch",
    "on_push": r"^\s{0,4}push:|^on:\s*\[?[^\n]*\bpush\b",
    "on_pull_request": r"^\s{0,4}pull_request:|^on:\s*\[?[^\n]*\bpull_request\b",
    "pull_request_target": r"pull_request_target",
    "if_condition": r"^\s+if:",
    "cache": r"actions/cache@|cache:\s*['\"]?(npm|pip|yarn|pnpm|bun|uv)|cache-dependency-path|Swatinem/rust-cache|setup-uv@[^\n]*\n[^\n]*enable-cache",
    "llm_action": r"anthropics/claude-code|claude-code-action|claude-code-base-action",
    "docker_build": r"docker/build-push-action|docker build|docker compose",
    "services": r"^\s+services:",
    "container": r"^\s+container:",
    "matrix": r"^\s+matrix:",
}


def static_flags(text: str) -> dict[str, Any]:
    flags: dict[str, Any] = {
        k: bool(re.search(p, text, re.M)) for k, p in STATIC_PATTERNS.items()
    }
    flags["crons"] = re.findall(r"cron:\s*['\"]([^'\"]+)['\"]", text)
    flags["runs_on"] = sorted(
        set(m.strip().strip("'\"") for m in re.findall(r"runs-on:\s*([^\n#]+)", text))
    )
    flags["reusable_uses"] = sorted(
        set(
            re.findall(
                r"uses:\s*([\w.-]+/[\w.-]+/\.github/workflows/[\w.-]+\.ya?ml)@", text
            )
        )
    )
    flags["actions_used"] = sorted(
        set(re.findall(r"uses:\s*([\w.-]+/[\w.-]+)(?:/[\w./-]+)?@", text))
    )
    return flags


def gather_repo(
    owner: str, repo: dict, since: str, until: str, sample: int, scratch: str
) -> dict:
    name = repo["name"]
    out: dict = {"repo": name, "visibility": repo["visibility"], "errors": []}
    try:
        wf_pages = (
            gh(f"repos/{owner}/{name}/actions/workflows?per_page=100", paginate=True)
            or []
        )
        wfs = [w for page in wf_pages for w in page.get("workflows", [])]
    except RuntimeError as e:
        out["errors"].append(str(e))
        wfs = []
    out["workflows"] = [
        {k: w.get(k) for k in ("id", "name", "path", "state")} for w in wfs
    ]
    files = {}
    for w in wfs:
        path = w.get("path") or ""
        if not path.startswith(".github/workflows/"):
            continue  # dynamic workflows (dependabot, pages, copilot) have no file
        try:
            blob = gh(f"repos/{owner}/{name}/contents/{path}")
            text = base64.b64decode(blob["content"]).decode("utf-8", "replace")
            dest = os.path.join(
                scratch, "repos", name, "workflows", os.path.basename(path)
            )
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            with open(dest, "w") as f:
                f.write(text)
            files[path] = text
        except RuntimeError as e:
            out["errors"].append(f"{path}: {e}")
    try:
        runs = list_runs(owner, name, since, until)
    except RuntimeError as e:
        out["errors"].append(str(e))
        runs = []
    out["runs_capped"] = len(runs) >= RUNS_CAP
    by_wf = defaultdict(list)
    for r in runs:
        by_wf[r["workflow_id"]].append(r)
    jobs_by_run = {}
    targets = []
    for rs in by_wf.values():
        ran = [
            r
            for r in sorted(rs, key=lambda r: r["run_started_at"] or "", reverse=True)
            if r["conclusion"] != "skipped" and r["status"] == "completed"
        ]
        targets += [r["id"] for r in ran[:sample]]
    with ThreadPoolExecutor(8) as ex:
        for rid, res in zip(
            targets, ex.map(lambda i: _safe_jobs(owner, name, i), targets)
        ):
            jobs, err = res
            if err:
                out["errors"].append(f"run {rid} jobs: {err}")
            else:
                jobs_by_run[rid] = jobs
    out["runs"] = runs
    out["jobs_by_run"] = {str(k): v for k, v in jobs_by_run.items()}
    out["static"] = {p: static_flags(t) for p, t in files.items()}
    try:
        rn = gh(f"repos/{owner}/{name}/actions/runners") or {}
        out["runners"] = [
            {
                "name": r["name"],
                "status": r["status"],
                "labels": [lbl["name"] for lbl in r["labels"]],
            }
            for r in rn.get("runners", [])
        ]
    except RuntimeError:
        out["runners"] = []
    return out


def _safe_jobs(owner: str, repo: str, run_id: int) -> tuple[list[dict], str | None]:
    try:
        return run_jobs(owner, repo, run_id), None
    except RuntimeError as e:
        return [], str(e)


# --- summarise ----------------------------------------------------------------
def summarize_repo(g: dict, window_days: float) -> list[dict]:
    rows = []
    runs_by_wf = defaultdict(list)
    for r in g["runs"]:
        runs_by_wf[r["workflow_id"]].append(r)
    for w in g["workflows"]:
        rs = runs_by_wf.get(w["id"], [])
        if not rs and w["state"] != "active":
            continue
        ran = [r for r in rs if r["conclusion"] != "skipped"]
        sampled = [
            g["jobs_by_run"][str(r["id"])]
            for r in ran
            if str(r["id"]) in g["jobs_by_run"]
        ]
        per_run = [sum(billed_minutes(j) for j in jobs) for jobs in sampled]
        mean_billed = statistics.mean(per_run) if per_run else 0.0
        est_window = mean_billed * len(ran)
        jobs = defaultdict(
            lambda: {"secs": [], "labels": set(), "billed": 0, "n": 0, "skipped": 0}
        )
        for jl in sampled:
            for j in jl:
                agg = jobs[j["name"]]
                agg["n"] += 1
                if j["conclusion"] == "skipped":
                    agg["skipped"] += 1
                    continue
                if j["secs"] is not None:
                    agg["secs"].append(j["secs"])
                agg["labels"].update(j["labels"])
                agg["billed"] += billed_minutes(j)
        job_rows = []
        for jn, a in sorted(jobs.items(), key=lambda kv: -kv[1]["billed"]):
            secs = sorted(a["secs"])
            labels = sorted(a["labels"])
            job_rows.append(
                {
                    "job": jn,
                    "sampled": a["n"],
                    "skipped": a["skipped"],
                    "median_s": round(statistics.median(secs)) if secs else None,
                    "p90_s": round(secs[int(0.9 * (len(secs) - 1))]) if secs else None,
                    "labels": labels,
                    "billed_share": round(a["billed"] / max(1, sum(per_run)), 3),
                    "hosted_linux_std": any(HOSTED_LINUX.match(lbl) for lbl in labels),
                }
            )
        concl = Counter(r["conclusion"] or r["status"] for r in rs)
        static = g["static"].get(w["path"], {})
        rows.append(
            {
                "key": f"{g['repo']}/{w['path']}",
                "repo": g["repo"],
                "visibility": g["visibility"],
                "workflow": w["name"],
                "path": w["path"],
                "state": w["state"],
                "runs": len(rs),
                "ran": len(ran),
                "events": dict(Counter(r["event"] for r in rs)),
                "conclusions": dict(concl),
                "bot_share": round(
                    sum(1 for r in rs if r["actor"] and BOT_ACTORS.search(r["actor"]))
                    / max(1, len(rs)),
                    2,
                ),
                "branches_top": Counter(r["head_branch"] for r in rs).most_common(5),
                "reruns": sum(1 for r in rs if (r["run_attempt"] or 1) > 1),
                "sampled_runs": len(per_run),
                "billed_per_run": round(mean_billed, 2),
                "est_billed_min_window": round(est_window),
                "est_billed_min_month": round(est_window * 30 / window_days),
                "jobs": job_rows,
                "static": static,
                "file": os.path.join(
                    "repos", g["repo"], "workflows", os.path.basename(w["path"])
                )
                if static
                else None,
            }
        )
    return rows


def make_units(rows: list[dict], max_units: int) -> dict:
    by_repo = defaultdict(int)
    for r in rows:
        by_repo[r["repo"]] += r["est_billed_min_month"]
    total = sum(by_repo.values()) or 1
    repos = sorted(by_repo, key=lambda k: -by_repo[k])
    units, rest = [], []
    for repo in repos:
        if by_repo[repo] / total >= HEAVY_SHARE and len(units) < max_units - 1:
            units.append({"key": repo, "repos": [repo], "est_month": by_repo[repo]})
        else:
            rest.append(repo)
    slots = max(1, max_units - len(units))
    packs = [
        {"key": f"pack-{i + 1}", "repos": [], "est_month": 0}
        for i in range(min(slots, len(rest)))
    ]
    for repo in (
        rest
    ):  # greedy balance by estimated minutes; zero-minute repos still get a home
        p = min(packs, key=lambda u: (u["est_month"], len(u["repos"])))
        p["repos"].append(repo)
        p["est_month"] += by_repo[repo]
    units += [p for p in packs if p["repos"]]
    for u in units:
        u["workflows"] = [r["key"] for r in rows if r["repo"] in u["repos"]]
    return {
        "units": units,
        "scope_est_month": total,
        "by_repo": dict(sorted(by_repo.items(), key=lambda kv: -kv[1])),
    }


def reusable_catalog(repo: str) -> list[dict]:
    owner, name = repo.split("/")
    items = gh(f"repos/{owner}/{name}/contents/.github/workflows") or []
    out = []
    for it in items:
        if not it["name"].endswith((".yml", ".yaml")):
            continue
        text = base64.b64decode(
            gh(f"repos/{owner}/{name}/contents/{it['path']}")["content"]
        ).decode("utf-8", "replace")
        if "workflow_call" not in text:
            continue
        head = re.search(r"^#.*?(?=^\S)", text, re.M | re.S)
        inputs = re.findall(
            r"^      ([\w-]+):\n\s+(?:description|type|required|default)", text, re.M
        )
        out.append(
            {
                "path": it["path"],
                "inputs": sorted(set(inputs)),
                "runs_on": sorted(
                    set(m.strip() for m in re.findall(r"runs-on:\s*([^\n#]+)", text))
                ),
                "header": (head.group(0)[:600] if head else ""),
            }
        )
    return out


def cmd_prepare(a) -> None:
    os.makedirs(a.scratch, exist_ok=True)
    since, until = dt.date.fromisoformat(a.since), dt.date.fromisoformat(a.until)
    window_days = max(1, (until - since).days + 1)
    # users/<u>/repos lists public repos only; the authenticated user's own private
    # repos come from /user/repos.
    if owner_kind(a.owner) == "orgs":
        repos = gh(f"orgs/{a.owner}/repos?per_page=100&type=all", paginate=True)
    elif gh("user")["login"].lower() == a.owner.lower():
        repos = gh(
            "user/repos?per_page=100&affiliation=owner&visibility=all", paginate=True
        )
    else:
        repos = gh(f"users/{a.owner}/repos?per_page=100&type=owner", paginate=True)
    repos = [
        {
            "name": r["name"],
            "visibility": r["visibility"],
            "archived": r["archived"],
            "fork": r["fork"],
        }
        for page in repos
        for r in page
    ]
    write_json(os.path.join(a.scratch, "repos.json"), repos)
    scope = [
        r
        for r in repos
        if not r["archived"] and (a.scope == "all" or r["visibility"] == a.scope)
    ]
    if a.repos:
        wanted = set(a.repos.split(","))
        scope = [r for r in scope if r["name"] in wanted]
    print(f"billing: {a.billing_months} months", file=sys.stderr)
    write_json(
        os.path.join(a.scratch, "billing.json"),
        gather_billing(a.owner, until, a.billing_months),
    )
    if a.reusable_repo:
        try:
            write_json(
                os.path.join(a.scratch, "reusable.json"),
                reusable_catalog(a.reusable_repo),
            )
        except RuntimeError as e:
            print(f"reusable catalog failed: {e}", file=sys.stderr)
    rows, runners, errors, capped = [], {}, [], []
    for r in scope:
        print(f"gather {r['name']}", file=sys.stderr)
        g = gather_repo(a.owner, r, a.since, a.until, a.sample, a.scratch)
        if g["errors"]:
            errors.append({"repo": r["name"], "errors": g["errors"]})
        if g["runs_capped"]:
            capped.append(r["name"])
        if g["runners"]:
            runners[r["name"]] = g["runners"]
        rows += summarize_repo(g, window_days)
    rows.sort(key=lambda x: -x["est_billed_min_month"])
    write_json(os.path.join(a.scratch, "runners.json"), runners)
    write_json(
        os.path.join(a.scratch, "summary.json"),
        {
            "window": {"since": a.since, "until": a.until, "days": window_days},
            "scope": a.scope,
            "rows": rows,
        },
    )
    units = make_units(rows, a.max_units)
    units.update(
        {"gather_errors": errors, "runs_capped": capped, "window_days": window_days}
    )
    write_json(os.path.join(a.scratch, "units.json"), units)
    json.dump(units, sys.stdout, indent=1)
    print()


def cmd_check(a) -> None:
    summ = json.load(open(os.path.join(a.scratch, "summary.json")))
    named, nfiles, bad = set(), 0, 0
    for f in glob.glob(os.path.join(a.scratch, "findings", "*.json")):
        nfiles += 1
        try:
            doc = json.load(open(f))
        except (OSError, json.JSONDecodeError):
            bad += 1
            print(f"UNREADABLE {f}")
            continue
        findings = doc.get("findings", []) if isinstance(doc, dict) else None
        reviewed = doc.get("reviewed_no_change", []) if isinstance(doc, dict) else None
        if not isinstance(findings, list) or not isinstance(reviewed, list):
            bad += 1
            print(f"UNREADABLE {f}")
            continue
        for x in findings + reviewed:
            named.add(x.get("workflow_key") if isinstance(x, dict) else x)
    gaps = [
        r
        for r in summ["rows"]
        if r["est_billed_min_month"] >= a.min_monthly and r["key"] not in named
    ]
    for r in gaps:
        print(f"UNCOVERED {r['key']} est_month={r['est_billed_min_month']}")
    status = "COMPLETE" if not gaps and not bad else "GAPS"
    print(
        f"STATUS={status} uncovered={len(gaps)} findings_files={nfiles} unreadable={bad}"
    )


def main() -> None:
    p = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    sub = p.add_subparsers(dest="cmd", required=True)
    pp = sub.add_parser("prepare")
    pp.add_argument("--scratch", required=True)
    pp.add_argument("--owner", required=True)
    pp.add_argument("--since", required=True)
    pp.add_argument("--until", required=True)
    pp.add_argument("--scope", choices=("private", "public", "all"), default="private")
    pp.add_argument("--repos", default="")
    pp.add_argument("--max-units", type=int, default=6)
    pp.add_argument("--sample", type=int, default=25)
    pp.add_argument("--billing-months", type=int, default=6)
    pp.add_argument("--reusable-repo", default="")
    pc = sub.add_parser("check")
    pc.add_argument("--scratch", required=True)
    pc.add_argument("--min-monthly", type=int, default=MIN_MONTHLY_DEFAULT)
    a = p.parse_args()
    {"prepare": cmd_prepare, "check": cmd_check}[a.cmd](a)


if __name__ == "__main__":
    main()
