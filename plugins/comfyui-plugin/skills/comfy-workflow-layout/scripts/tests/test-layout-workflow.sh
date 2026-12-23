#!/usr/bin/env bash
# shellcheck disable=SC2016  # ${CLAUDE_SKILL_DIR} is matched literally in SKILL.md
# Smoke test for the bundled layout_workflow.py (#3669). Pins:
#   - the script ships with the skill, so ${CLAUDE_SKILL_DIR}/scripts/... resolves;
#   - a small grouped workflow whose nodes all sit on top of each other comes
#     out with no overlaps (--verify passes, and an independent check agrees),
#     title bars included (LiteGraph draws them above pos[1]), with links, node
#     ids and sizes unchanged and the group re-fitted;
#   - schema 1 dict links, {"0": x, "1": y} positions and link reroute points
#     are handled, and a reroute moves with the nodes it connects;
#   - --in-place and -o are mutually exclusive (argparse exit 2);
#   - SKILL.md runs the script through ${CLAUDE_SKILL_DIR} and no longer names
#     the project-relative `.venv/bin/python scripts/layout_workflow.py` path.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill_dir="$here/../.."
script="$skill_dir/scripts/layout_workflow.py"
skill_md="$skill_dir/SKILL.md"

command -v python3 >/dev/null || { echo "SKIP: python3 not installed"; exit 0; }

pass=0
fail=0
check() {
  if [[ "$2" == true ]]; then
    echo "PASS $1"; pass=$((pass + 1))
  else
    echo "FAIL $1"; fail=$((fail + 1))
  fi
}

check "L1 layout_workflow.py is bundled with the skill" \
  "$([[ -f "$script" ]] && echo true || echo false)"

work="$(mktemp -d)"
[[ -n "$work" && -d "$work" ]] || { echo "FAIL mktemp -d"; exit 1; }
trap 'rm -rf "$work"' EXIT

# Five nodes in a chain with one branch, all stacked at the same position,
# three of them inside one authored group.
cat >"$work/wf.json" <<'JSON'
{
  "last_node_id": 5,
  "last_link_id": 4,
  "nodes": [
    {"id": 1, "type": "CheckpointLoaderSimple", "pos": [100, 100], "size": [300, 100], "inputs": [], "outputs": [{"name": "MODEL", "type": "MODEL", "links": [1]}, {"name": "CLIP", "type": "CLIP", "links": [2]}]},
    {"id": 2, "type": "CLIPTextEncode", "pos": [110, 110], "size": [300, 150], "inputs": [{"name": "clip", "type": "CLIP", "link": 2}], "outputs": [{"name": "CONDITIONING", "type": "CONDITIONING", "links": [3]}], "widgets_values": ["a cat"]},
    {"id": 3, "type": "KSampler", "pos": [120, 120], "size": [300, 250], "inputs": [{"name": "model", "type": "MODEL", "link": 1}, {"name": "positive", "type": "CONDITIONING", "link": 3}], "outputs": [{"name": "LATENT", "type": "LATENT", "links": [4]}], "widgets_values": [42, "fixed", 20, 7, "euler", "normal", 1]},
    {"id": 4, "type": "VAEDecode", "pos": [130, 130], "size": [200, 50], "inputs": [{"name": "samples", "type": "LATENT", "link": 4}], "outputs": [{"name": "IMAGE", "type": "IMAGE", "links": []}]},
    {"id": 5, "type": "EmptyLatentImage", "pos": [140, 140], "size": [300, 110], "inputs": [], "outputs": [{"name": "LATENT", "type": "LATENT", "links": []}]}
  ],
  "links": [
    [1, 1, 0, 3, 0, "MODEL"],
    [2, 1, 1, 2, 0, "CLIP"],
    [3, 2, 0, 3, 1, "CONDITIONING"],
    [4, 3, 0, 4, 0, "LATENT"]
  ],
  "groups": [
    {"title": "Prompt", "bounding": [0, 0, 600, 500], "color": "#3f789e"}
  ],
  "config": {},
  "extra": {"keep": "me"},
  "version": 0.4
}
JSON

set +e
out="$(python3 "$script" --verify -o "$work/out.json" "$work/wf.json" 2>&1)"
rc=$?
set -e
check "L2 the script lays out the fixture and --verify passes (rc=$rc)" \
  "$([[ $rc -eq 0 && -f "$work/out.json" ]] && echo true || echo false)"
check "L3 the summary line names the node count and output path" \
  "$([[ "$out" == "5 nodes ("*"-> $work/out.json" ]] && echo true || echo false)"

# Independent check of the output: overlap-free, wiring and identity preserved.
set +e
verdict="$(python3 - "$work/wf.json" "$work/out.json" <<'PY' 2>&1
import json, sys
src = json.load(open(sys.argv[1]))
out = json.load(open(sys.argv[2]))
problems = []
if out["links"] != src["links"]:
    problems.append("links changed")
if [n["id"] for n in out["nodes"]] != [n["id"] for n in src["nodes"]]:
    problems.append("node ids changed")
if [n["size"] for n in out["nodes"]] != [n["size"] for n in src["nodes"]]:
    problems.append("node sizes changed")
if out.get("extra") != src.get("extra"):
    problems.append("extra block changed")
TITLE = 30
boxes = [(n["id"], n["pos"][0], n["pos"][1] - TITLE, n["size"][0], n["size"][1] + TITLE) for n in out["nodes"]]
for i, a in enumerate(boxes):
    for b in boxes[i + 1:]:
        if a[1] < b[1] + b[3] and b[1] < a[1] + a[3] and a[2] < b[2] + b[4] and b[2] < a[2] + a[4]:
            problems.append(f"nodes {a[0]} and {b[0]} overlap")
if out["groups"][0]["bounding"] == src["groups"][0]["bounding"]:
    problems.append("group bounding box was not re-fitted")
print("OK" if not problems else "; ".join(problems))
PY
)"
set -e
check "L4 output has no overlaps and keeps links, ids, sizes, extra; group re-fitted ($verdict)" \
  "$([[ "$verdict" == OK ]] && echo true || echo false)"

set +e
err="$(python3 "$script" --in-place -o "$work/x.json" "$work/wf.json" 2>&1 >/dev/null)"
rc=$?
set -e
check "L5 --in-place with -o is rejected (rc=$rc)" \
  "$([[ $rc -eq 2 && "$err" == *"not allowed with argument"* ]] && echo true || echo false)"

# Two unlinked stacked nodes and a tall Note beneath the lower one: place_notes
# parks the Note above its neighbour, onto the upper node, so --verify fails.
# --in-place must then leave the original file untouched.
cat >"$work/overlap.json" <<'JSON'
{"nodes": [
 {"id": 1, "type": "A", "pos": [0, 0], "size": [300, 100], "inputs": [], "outputs": []},
 {"id": 2, "type": "B", "pos": [0, 200], "size": [300, 100], "inputs": [], "outputs": []},
 {"id": 3, "type": "Note", "pos": [0, 320], "size": [300, 200], "inputs": [], "outputs": [], "widgets_values": ["n"]}
], "links": [], "groups": [], "config": {}, "extra": {}}
JSON
cp "$work/overlap.json" "$work/overlap.orig.json"
set +e
err="$(python3 "$script" --in-place --verify "$work/overlap.json" 2>&1 >/dev/null)"
rc=$?
set -e
check "L9 --in-place --verify on an overlapping result exits 1 and leaves the file unchanged (rc=$rc)" \
  "$([[ $rc -eq 1 && "$err" == *"Overlap detected"* ]] && cmp -s "$work/overlap.json" "$work/overlap.orig.json" && echo true || echo false)"

# Older position dicts, schema 1 links and a link reroute point.
cat >"$work/v1.json" <<'JSON'
{"version": 1, "nodes": [
 {"id": 1, "type": "A", "pos": {"0": 1000, "1": 1000}, "size": {"0": 300, "1": 100}, "inputs": [], "outputs": []},
 {"id": 2, "type": "B", "pos": [1400, 1000], "size": [300, 100], "inputs": [], "outputs": []}
], "links": [{"id": 7, "origin_id": 1, "origin_slot": 0, "target_id": 2, "target_slot": 0, "type": "X"}],
 "groups": [], "extra": {"reroutes": [{"id": 1, "pos": [1350, 1020], "linkIds": [7]}]}}
JSON
set +e
verdict="$(python3 "$script" --quiet --verify -o "$work/v1out.json" "$work/v1.json" 2>&1 \
  && python3 -c 'import json, sys
w = json.load(open(sys.argv[1]))
a, b = (n["pos"] for n in w["nodes"])
r = w["extra"]["reroutes"][0]["pos"]
print("OK" if a[0] < r[0] < b[0] and abs(r[1] - a[1]) < 100 else (a, b, r))' "$work/v1out.json" 2>&1)"
set -e
check "L10 schema 1 links, dict positions and reroute points ($verdict)" \
  "$([[ "$verdict" == OK ]] && echo true || echo false)"

grants="$(grep -E '^allowed-tools:' "$skill_md" || true)"
check "L6 SKILL.md runs the bundled script through \${CLAUDE_SKILL_DIR}" \
  "$(grep -qF 'python3 ${CLAUDE_SKILL_DIR}/scripts/layout_workflow.py' "$skill_md" && echo true || echo false)"
check "L7 SKILL.md grants exactly that invocation" \
  "$(grep -qF 'Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/layout_workflow.py *)' <<<"$grants" && echo true || echo false)"
check "L8 SKILL.md no longer names the project-relative script path" \
  "$(grep -qE '\.venv/bin/python scripts/layout_workflow\.py' "$skill_md" && echo false || echo true)"

echo "Passed: $pass, Failed: $fail"
[[ $fail -eq 0 ]]
