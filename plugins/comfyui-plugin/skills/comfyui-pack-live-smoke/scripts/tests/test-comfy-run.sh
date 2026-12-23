#!/usr/bin/env bash
# shellcheck disable=SC2016  # ${CLAUDE_SKILL_DIR} is matched literally in SKILL.md
# Smoke test for the bundled comfy_run.py (#3669), against a stub ComfyUI API
# on 127.0.0.1 (random port). Pins:
#   - the script ships with the skill, so ${CLAUDE_SKILL_DIR}/scripts/... resolves;
#   - a UI-format workflow is converted and queued: widget values map to
#     inputs, the control_after_generate value after `seed` is skipped, a link
#     becomes [src_id, slot], a bypassed node passes through to its producer,
#     and a Note node is dropped;
#   - /history is polled until the prompt id appears and the output filename
#     is printed; a 400 with node_errors is reported, not raised;
#   - the docstring no longer names the source repo's ../tooling/scripts path;
#   - SKILL.md runs the bundled script through ${CLAUDE_SKILL_DIR} with a
#     matching grant.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill_dir="$here/../.."
script="$skill_dir/scripts/comfy_run.py"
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

check "C1 comfy_run.py is bundled with the skill" \
  "$([[ -f "$script" ]] && echo true || echo false)"

work="$(mktemp -d)"
[[ -n "$work" && -d "$work" ]] || { echo "FAIL mktemp -d"; exit 1; }
server_pid=""
cleanup() {
  if [[ -n "$server_pid" ]]; then kill "$server_pid" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT

# Stub ComfyUI: /object_info schema, POST /prompt records the body and answers
# a prompt_id (or 400 + node_errors once a "reject" file exists), and
# /history/<id> answers the finished entry.
cat >"$work/stub.py" <<'PY'
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

work = Path(sys.argv[1])
OBJECT_INFO = {
    "Loader": {"input": {"required": {"name": ["STRING", {}]}}},
    "Sampler": {"input": {
        "required": {"model": ["MODEL"], "seed": ["INT", {"control_after_generate": True}], "steps": ["INT", {}]},
    }, "input_order": {"required": ["model", "seed", "steps"]}},
    "Passthrough": {"input": {"required": {"model": ["MODEL"]}}},
    "Save": {"input": {"required": {"model": ["MODEL"], "prefix": ["STRING", {}]}}},
}

class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, code, body):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/api/object_info":
            return self.reply(200, OBJECT_INFO)
        if self.path == "/api/history/pid-1":
            return self.reply(200, {"pid-1": {
                "status": {"status_str": "success"},
                "outputs": {"4": {"images": [{"filename": "out_00001_.png", "subfolder": "smoke", "type": "output"}]}},
            }})
        self.reply(404, {})

    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"]))
        if self.path != "/api/prompt":
            return self.reply(404, {})
        (work / "posted.json").write_bytes(body)
        if (work / "reject").exists():
            return self.reply(400, {"error": {"message": "bad graph"}, "node_errors": {"4": {"errors": ["missing prefix"]}}})
        self.reply(200, {"prompt_id": "pid-1"})

srv = HTTPServer(("127.0.0.1", 0), H)
(work / "port").write_text(str(srv.server_address[1]))
srv.serve_forever()
PY

python3 "$work/stub.py" "$work" &
server_pid=$!
for _ in $(seq 1 50); do
  [[ -s "$work/port" ]] && break
  sleep 0.1
done
[[ -s "$work/port" ]] || { echo "FAIL stub server did not start"; exit 1; }
host="127.0.0.1:$(<"$work/port")"

# Loader -> Sampler (seed + control value + steps) -> bypassed Passthrough -> Save, plus a Note.
cat >"$work/wf.json" <<'JSON'
{
  "nodes": [
    {"id": 1, "type": "Loader", "mode": 0, "inputs": [], "outputs": [{"name": "MODEL", "type": "MODEL"}], "widgets_values": ["model.safetensors"]},
    {"id": 2, "type": "Sampler", "mode": 0, "inputs": [{"name": "model", "type": "MODEL", "link": 1}], "outputs": [{"name": "MODEL", "type": "MODEL"}], "widgets_values": [42, "randomize", 20]},
    {"id": 3, "type": "Passthrough", "mode": 4, "inputs": [{"name": "model", "type": "MODEL", "link": 2}], "outputs": [{"name": "MODEL", "type": "MODEL"}]},
    {"id": 4, "type": "Save", "mode": 0, "inputs": [{"name": "model", "type": "MODEL", "link": 3}], "outputs": [], "widgets_values": ["smoke"]},
    {"id": 5, "type": "Note", "mode": 0, "inputs": [], "outputs": [], "widgets_values": ["just a note"]}
  ],
  "links": [[1, 1, 0, 2, 0, "MODEL"], [2, 2, 0, 3, 0, "MODEL"], [3, 3, 0, 4, 0, "MODEL"]]
}
JSON

set +e
out="$(python3 "$script" --host "$host" --timeout 20 "$work/wf.json" 2>&1)"
rc=$?
set -e
check "C2 a successful run exits 0 and prints the output file (rc=$rc)" \
  "$([[ $rc -eq 0 && "$out" == *"success -> ['smoke/out_00001_.png']"* ]] && echo true || echo false)"

set +e
verdict="$(python3 - "$work/posted.json" <<'PY' 2>&1
import json, sys
prompt = json.load(open(sys.argv[1]))["prompt"]
want = {
    "1": {"class_type": "Loader", "inputs": {"name": "model.safetensors"}},
    "2": {"class_type": "Sampler", "inputs": {"model": ["1", 0], "seed": 42, "steps": 20}},
    "4": {"class_type": "Save", "inputs": {"model": ["2", 0], "prefix": "smoke"}},
}
print("OK" if prompt == want else f"got {json.dumps(prompt, sort_keys=True)}")
PY
)"
set -e
check "C3 the API prompt skips the control value, resolves the bypass, drops the Note ($verdict)" \
  "$([[ "$verdict" == OK ]] && echo true || echo false)"

# An API-format file is posted unchanged.
cat >"$work/api.json" <<'JSON'
{"1": {"class_type": "Loader", "inputs": {"name": "m"}}}
JSON
set +e
python3 "$script" --host "$host" --timeout 20 "$work/api.json" >/dev/null 2>&1
rc=$?
set -e
check "C10 an API-format file is queued as it is (rc=$rc)" \
  "$([[ $rc -eq 0 ]] && python3 -c '
import json, sys
sys.exit(json.load(open(sys.argv[1]))["prompt"] != json.load(open(sys.argv[2])))' "$work/posted.json" "$work/api.json" && echo true || echo false)"

touch "$work/reject"
set +e
out="$(python3 "$script" --host "$host" --timeout 20 "$work/wf.json" 2>&1)"
rc=$?
set -e
check "C4 a 400 from /prompt is reported with its node_errors and exits non-zero (rc=$rc)" \
  "$([[ $rc -ne 0 && "$out" == *"HTTP 400"* && "$out" == *"node 4:"*"missing prefix"* ]] && echo true || echo false)"

# graph_to_api unit cases, imported from the script's directory (no server).
set +e
verdict="$(python3 - "$(dirname "$script")" <<'PY' 2>&1
import sys
sys.path.insert(0, sys.argv[1])
from comfy_run import graph_to_api

oinfo = {
    "Loader": {"input": {"required": {"name": ["STRING", {}]}}},
    "IntNode": {"input": {"required": {"value": ["INT", {}]}}},
    "Sampler": {"input": {"required": {"model": ["MODEL"], "seed": ["INT", {}], "steps": ["INT", {}], "cfg": ["FLOAT", {}]}}},
}
problems = []

# A linked widget input still consumes its widgets_values slot (and the seed control slot).
wf = {"nodes": [
    {"id": 1, "type": "Loader", "inputs": [], "outputs": [{"type": "MODEL"}], "widgets_values": ["m"]},
    {"id": 2, "type": "IntNode", "inputs": [], "outputs": [{"type": "INT"}], "widgets_values": [7]},
    {"id": 3, "type": "Sampler", "inputs": [{"name": "model", "type": "MODEL", "link": 1}, {"name": "seed", "type": "INT", "link": 2, "widget": {"name": "seed"}}], "outputs": [], "widgets_values": [42, "randomize", 20, 7.5]},
], "links": [[1, 1, 0, 3, 0, "MODEL"], [2, 2, 0, 3, 1, "INT"]]}
got = graph_to_api(wf, oinfo)["3"]["inputs"]
if got != {"model": ["1", 0], "seed": ["2", 0], "steps": 20, "cfg": 7.5}:
    problems.append(f"linked widget: {got}")

# A Reroute is followed to its source, and a PrimitiveNode's value replaces the link.
wf = {"nodes": [
    {"id": 1, "type": "Loader", "inputs": [], "outputs": [{"type": "MODEL"}], "widgets_values": ["m"]},
    {"id": 4, "type": "Reroute", "inputs": [{"name": "", "type": "*", "link": 1}], "outputs": [{"type": "MODEL"}]},
    {"id": 6, "type": "PrimitiveNode", "inputs": [], "outputs": [{"type": "INT"}], "widgets_values": [30, "fixed"]},
    {"id": 5, "type": "Sampler", "inputs": [{"name": "model", "type": "MODEL", "link": 2}, {"name": "steps", "type": "INT", "link": 3, "widget": {"name": "steps"}}], "outputs": [], "widgets_values": [1, "fixed", 20, 8.0]},
], "links": [[1, 1, 0, 4, 0, "MODEL"], [2, 4, 0, 5, 0, "MODEL"], [3, 6, 0, 5, 1, "INT"]]}
prompt = graph_to_api(wf, oinfo)
got = prompt["5"]["inputs"]
if got != {"model": ["1", 0], "seed": 1, "steps": 30, "cfg": 8.0} or "4" in prompt or "6" in prompt:
    problems.append(f"reroute/primitive: {prompt}")

# rgthree's frontend reroute is not in /object_info and resolves like Reroute.
wf = {"nodes": [
    {"id": 1, "type": "Loader", "inputs": [], "outputs": [{"type": "MODEL"}], "widgets_values": ["m"]},
    {"id": 7, "type": "Reroute (rgthree)", "inputs": [{"name": "", "type": "*", "link": 1}], "outputs": [{"type": "MODEL"}]},
    {"id": 8, "type": "Sampler", "inputs": [{"name": "model", "type": "MODEL", "link": 2}], "outputs": [], "widgets_values": [1, "fixed", 20, 8.0]},
], "links": [[1, 1, 0, 7, 0, "MODEL"], [2, 7, 0, 8, 0, "MODEL"]]}
try:
    prompt = graph_to_api(wf, oinfo)
    if prompt["8"]["inputs"]["model"] != ["1", 0] or "7" in prompt:
        problems.append(f"rgthree reroute: {prompt}")
except SystemExit as e:
    problems.append(f"rgthree reroute: {e}")

# A muted node passes nothing through; a bypassed one prefers the same slot index.
two = [{"name": "a", "type": "MODEL", "link": 1}, {"name": "b", "type": "MODEL", "link": 2}]
for mode, want in ((2, None), (4, ["2", 0])):
    wf = {"nodes": [
        {"id": 1, "type": "Loader", "inputs": [], "outputs": [{"type": "MODEL"}], "widgets_values": ["m"]},
        {"id": 2, "type": "Loader", "inputs": [], "outputs": [{"type": "MODEL"}], "widgets_values": ["n"]},
        {"id": 3, "type": "Two", "mode": mode, "inputs": two, "outputs": [{"type": "MODEL"}, {"type": "MODEL"}]},
        {"id": 4, "type": "Sampler", "inputs": [{"name": "model", "type": "MODEL", "link": 3}], "outputs": [], "widgets_values": [1, "fixed", 20, 8.0]},
    ], "links": [[1, 1, 0, 3, 0, "MODEL"], [2, 2, 0, 3, 1, "MODEL"], [3, 3, 1, 4, 0, "MODEL"]]}
    got = graph_to_api(wf, oinfo)["4"]["inputs"].get("model")
    if got != want:
        problems.append(f"mode {mode}: {got}")

# A forceInput socket owns no widgets_values slot; named values win; lists are wrapped.
oinfo["Mixed"] = {"input": {"required": {"n": ["INT", {"forceInput": True}], "text": ["STRING", {}], "pts": ["STRING", {}], "extra": ["INT", {"default": 5}]}}}
wf = {"nodes": [{"id": 1, "type": "Mixed", "inputs": [], "outputs": [], "widgets_values": ["old", [1, 2]], "widgets_values_named": {"text": "new"}}], "links": []}
got = graph_to_api(wf, oinfo)["1"]["inputs"]
if got != {"text": "new", "pts": {"__value__": [1, 2]}, "extra": 5}:
    problems.append(f"forceInput/named/list/default: {got}")

# Inputs and nodes it cannot map stop the run instead of queueing wrong values.
oinfo["Dyn"] = {"input": {"required": {"format": ["COMFY_DYNAMICCOMBO_V3", {}]}}}
for extra in ({"nodes": [{"id": 1, "type": "Dyn"}]}, {"nodes": [{"id": 1, "type": "sg-1"}], "definitions": {"subgraphs": [{"id": "sg-1"}]}}):
    try:
        problems.append(f"not refused: {graph_to_api({'links': [], **extra}, oinfo)}")
    except SystemExit as e:
        if "comfy run" not in str(e):
            problems.append(f"refusal names no alternative: {e}")

print("OK" if not problems else "; ".join(problems))
PY
)"
set -e
check "C9 graph_to_api: slots, reroutes, primitives, mute/bypass, named values, refusals ($verdict)" \
  "$([[ "$verdict" == OK ]] && echo true || echo false)"

check "C5 the docstring no longer names the source repo's ../tooling/scripts path" \
  "$([[ -f "$script" ]] && ! grep -qF '../tooling/scripts' "$script" && echo true || echo false)"
grants="$(grep -E '^allowed-tools:' "$skill_md" || true)"
check "C6 SKILL.md runs the bundled script through \${CLAUDE_SKILL_DIR}" \
  "$(grep -qF 'python3 ${CLAUDE_SKILL_DIR}/scripts/comfy_run.py' "$skill_md" && echo true || echo false)"
check "C7 SKILL.md grants exactly that invocation" \
  "$(grep -qF 'Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/comfy_run.py *)' <<<"$grants" && echo true || echo false)"
check "C8 SKILL.md no longer runs a bare comfy_run.py the user must supply" \
  "$(grep -qE 'python3 comfy_run\.py|comfy_run\.py`-style' "$skill_md" && echo false || echo true)"

echo "Passed: $pass, Failed: $fail"
[[ $fail -eq 0 ]]
