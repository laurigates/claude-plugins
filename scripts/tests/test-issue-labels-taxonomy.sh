#!/usr/bin/env bash
# shellcheck disable=SC2015  # `cond && ok || notok` is this repo's assertion idiom
# Guard for .github/issue-labels.json: every plugin directory has a build:
# entry routing its files, no entry outlives its directory, and the taxonomy
# passes issue-labels.py's own provision checks.
#
# Why: the issue-labels workflow labels PRs and issues from this file. A new
# plugin without an entry gets no build: label, silently, which is the gap the
# retired pr-auto-label.yml closed by minting a label per directory.
#
# Case B feeds a taxonomy missing one plugin and requires the guard to name it,
# so a guard that compares nothing cannot pass.
#
# Case D: every workflow that files a report attaches a type and a routing label
# itself (#4082). An issue opened with GITHUB_TOKEN starts no workflow, so the
# issue-labels workflow never sees it and the weekly audit listed each report.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
tool="$repo_root/plugins/git-plugin/scripts/issue-labels.py"
taxonomy="$repo_root/.github/issue-labels.json"

pass_count=0
fail_count=0
ok() { pass_count=$((pass_count + 1)); echo "PASS: $1"; }
notok() { fail_count=$((fail_count + 1)); echo "FAIL: $1" >&2; }

# problems <taxonomy> — one line per plugin dir without an entry, entry without
# a dir, entry whose paths are not exactly "plugins/<dir>/**", and provision problem.
problems() {
  python3 - "$repo_root" "$1" "$tool" <<'PY'
import importlib.util, json, pathlib, sys
root, tax_path, tool = pathlib.Path(sys.argv[1]), sys.argv[2], sys.argv[3]
spec = importlib.util.spec_from_file_location("issue_labels", tool)
mod = importlib.util.module_from_spec(spec)
sys.modules["issue_labels"] = mod
spec.loader.exec_module(mod)
tax = json.load(open(tax_path))
for p in mod.check_taxonomy(tax, for_provision=True):
    print(f"taxonomy: {p}")
dirs = {d.name for d in root.glob("plugins/*-plugin") if (d / ".claude-plugin/plugin.json").is_file()}
build = tax.get("build") or {}
for d in sorted(dirs - set(build)):
    print(f"missing: {d} has no build entry")
for k in sorted(set(build) - dirs):
    print(f"orphan: build.{k} names no plugin directory")
for k in sorted(set(build) & dirs):
    if build[k].get("paths") != [f"plugins/{k}/**"]:
        print(f"paths: build.{k}.paths must be [\"plugins/{k}/**\"]")
PY
}

echo "=== A: the real taxonomy ==="
out=$(problems "$taxonomy")
[ -z "$out" ] && ok "every plugin routed, no orphans, provision-clean" || notok "problems: $out"
count=$(jq '.build | length' "$taxonomy")
[ "$count" -gt 0 ] && ok "taxonomy has $count build entries" || notok "no build entries read"

echo "=== B: a plugin dropped from the taxonomy is named ==="
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
first=$(jq -r '.build | keys[0]' "$taxonomy")
jq --arg k "$first" 'del(.build[$k])' "$taxonomy" >"$tmp/tax.json"
out=$(problems "$tmp/tax.json")
grep -qF "missing: $first" <<<"$out" && ok "missing $first reported" || notok "missing $first not reported: $out"

echo "=== C: a wrong path glob is named ==="
jq --arg k "$first" '.build[$k].paths = ["other/**"]' "$taxonomy" >"$tmp/tax.json"
out=$(problems "$tmp/tax.json")
grep -qF "paths: build.$first" <<<"$out" && ok "wrong glob reported" || notok "wrong glob not reported: $out"

echo "=== D: filed reports carry a type and a routing label ==="
# unlabelled <workflow dir> — one line per filing step that lacks either label.
unlabelled() {
  python3 - "$1" "$repo_root/.github/workflows/issue-labels.yml" <<'PY'
import pathlib, re, sys, yaml
types = set(yaml.safe_load(open(sys.argv[2]))["jobs"]["issue-labels"]["with"]["type-labels"].split(","))
seen = 0
for wf in sorted(pathlib.Path(sys.argv[1]).glob("*.yml")):
    for job in (yaml.safe_load(wf.read_text()).get("jobs") or {}).values():
        for step in job.get("steps") or []:
            w, run = step.get("with") or {}, step.get("run") or ""
            if "script-to-issue@" in step.get("uses", "") and w.get("script"):
                lists = [f"{w['label']},{w.get('extra-labels', 'maintenance')}"]
            else:
                lists = re.findall(r"publish-agent-issue\.sh(?:[^\n]*\\\n)*?[^\n]*--label \"([^\"$]+)\"", run)
            for labels in lists:
                seen += 1
                got = [x.strip() for x in labels.split(",")]
                if not types & set(got):
                    print(f"{wf.name}: no type label in {labels}")
                if not any(x.startswith(("build:", "area:", "core:")) for x in got):
                    print(f"{wf.name}: no routing label in {labels}")
print(f"SEEN={seen}", file=sys.stderr)
PY
}
out=$(unlabelled "$repo_root/.github/workflows" 2>"$tmp/seen")
seen=$(sed -n 's/^SEEN=//p' "$tmp/seen")
[ -z "$out" ] && ok "every filing step attaches both" || notok "$out"
[ "${seen:-0}" -ge 11 ] && ok "$seen filing steps read" || notok "only ${seen:-0} filing steps read: $(cat "$tmp/seen")"
mkdir "$tmp/wf"
sed 's/"research-radar,maintenance,core:agent"/"research-radar"/' "$repo_root/.github/workflows/research-radar.yml" >"$tmp/wf/research-radar.yml"
out=$(unlabelled "$tmp/wf" 2>/dev/null)
[ "$(grep -c '^research-radar.yml: no ' <<<"$out")" -eq 2 ] && ok "a report with only its own label is named twice" || notok "bare report not reported: $out"

echo "PASSED=$pass_count FAILED=$fail_count"
[ "$fail_count" -eq 0 ]
