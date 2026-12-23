#!/usr/bin/env python
"""Run ComfyUI workflow JSON(s) headlessly via the HTTP API.

Converts a saved UI-format workflow graph to the /prompt API format (the
frontend's graphToPrompt, reimplemented), queues it, and polls /history until
done. Prints the output filenames, or the node validation errors on failure.

Handles the three things a naive converter gets wrong:
  * connection inputs vs widget inputs (resolved via /object_info input_order)
  * `control_after_generate` widgets (seed/noise_seed insert an EXTRA value in
    widgets_values that is NOT a node input — must be skipped)
  * bypassed nodes (mode 4) / muted (mode 2): the node is dropped and each of
    its outputs passes through to its first same-typed input

Usage (from the ComfyUI install root, so relative workflow paths resolve;
the host defaults to $COMFYUI_HOST, else 127.0.0.1:8188):
    python3 comfy_run.py <workflow.json> [<workflow.json> ...]
    python3 comfy_run.py --host 127.0.0.1:8188 --timeout 600 wf.json
"""

import argparse
import json
import os
import time
import urllib.request

WIDGET_TYPES = {"INT", "FLOAT", "STRING", "BOOLEAN", "COMBO"}
REROUTE_TYPES = {"Reroute", "Reroute (rgthree)"}  # frontend-only pass-throughs
SKIP_TYPES = {"Note", "MarkdownNote", "PrimitiveNode"} | REROUTE_TYPES
BYPASS_MODES = {2, 4}  # 2 = muted, 4 = bypassed
PRIMITIVE = object()  # resolve() marker: the link carries a PrimitiveNode value


def api(host, path, payload=None):
    url = f"http://{host}{path}"
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(
        url, data=data, headers={"Content-Type": "application/json"} if data else {}
    )
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read())


def is_widget(stype):
    return isinstance(stype, list) or stype in WIDGET_TYPES


def graph_to_api(wf, oinfo):
    """UI workflow dict -> {node_id: {class_type, inputs}} API prompt."""
    nodes = wf["nodes"]
    byid = {n["id"]: n for n in nodes}
    linkmap = {
        lk[0]: (lk[1], lk[2]) for lk in wf["links"]
    }  # link_id -> (src_id, src_slot)

    def resolve(node_id, slot):
        """Follow bypass/mute and Reroute pass-through to a real producing
        (node, slot); a PrimitiveNode resolves to (PRIMITIVE, its value)."""
        n = byid[node_id]
        if n["type"] in REROUTE_TYPES:
            for inp in n.get("inputs", []):
                if inp.get("link") is not None:
                    return resolve(*linkmap[inp["link"]])
            return None
        if n["type"] == "PrimitiveNode":
            wv = n.get("widgets_values") or []
            return (PRIMITIVE, wv[0]) if wv else None
        if n.get("mode") in BYPASS_MODES:
            out_type = n["outputs"][slot]["type"]
            for inp in n["inputs"]:
                if inp.get("type") == out_type and inp.get("link") is not None:
                    return resolve(*linkmap[inp["link"]])
            return None
        return (node_id, slot)

    prompt = {}
    for n in nodes:
        if n.get("mode") in BYPASS_MODES or n["type"] in SKIP_TYPES:
            continue
        if n["type"] not in oinfo:
            raise SystemExit(f"node type not registered: {n['type']} (id {n['id']})")
        spec = oinfo[n["type"]]["input"]
        defs = {**spec.get("required", {}), **spec.get("optional", {})}
        # input_order is present on some nodes; otherwise dict insertion order
        # (which ComfyUI preserves from INPUT_TYPES) is authoritative.
        io = spec.get("input_order") or {}
        order = (io.get("required") or list(spec.get("required", {}))) + (
            io.get("optional") or list(spec.get("optional", {}))
        )
        by_name = {inp["name"]: inp for inp in n.get("inputs", [])}
        wv = n.get("widgets_values", [])
        wi = 0
        inputs = {}
        for name in order:
            stype = defs[name][0]
            opts = (
                defs[name][1]
                if len(defs[name]) > 1 and isinstance(defs[name][1], dict)
                else {}
            )
            linked = by_name.get(name, {}).get("link") is not None
            if is_widget(stype):
                # A widget converted to an input keeps its slot in
                # widgets_values, so it consumes that slot even when linked.
                if wi < len(wv) and not linked:
                    inputs[name] = wv[wi]
                wi += 1
                # The frontend injects a control_after_generate widget for
                # any INT widget named seed/noise_seed, adding an extra
                # widgets_values entry that is NOT a node input. Some nodes
                # (e.g. PiDDecode) don't set the object_info opt, so mirror
                # the frontend's name-based rule as well as the opt.
                if opts.get("control_after_generate") or (
                    stype == "INT" and name in ("seed", "noise_seed")
                ):
                    wi += 1  # skip the control_after_generate value (not an input)
            if linked:
                r = resolve(*linkmap[by_name[name]["link"]])
                if r is None:
                    continue
                if r[0] == PRIMITIVE:
                    inputs[name] = r[1]
                else:
                    inputs[name] = [str(r[0]), r[1]]
        prompt[str(n["id"])] = {"class_type": n["type"], "inputs": inputs}
    return prompt


def run(host, wf_path, timeout):
    wf = json.loads(open(wf_path).read())
    oinfo = api(host, "/object_info")
    prompt = graph_to_api(wf, oinfo)
    try:
        res = api(host, "/prompt", {"prompt": prompt})
    except urllib.error.HTTPError as e:
        body = e.read().decode()
        print(f"  ✗ {wf_path}: HTTP {e.code}")
        try:
            err = json.loads(body)
            print("    error:", err.get("error"))
            for nid, ne in err.get("node_errors", {}).items():
                print(f"    node {nid}: {ne}")
        except Exception:
            print("   ", body[:500])
        return None
    pid = res["prompt_id"]
    deadline = time.time() + timeout
    while time.time() < deadline:
        hist = api(host, f"/history/{pid}")
        if pid in hist:
            entry = hist[pid]
            status = entry.get("status", {})
            outs = []
            for node_out in entry.get("outputs", {}).values():
                for img in node_out.get("images", []):
                    outs.append(
                        f"{img.get('subfolder', '')}/{img['filename']}".lstrip("/")
                    )
            ok = status.get("status_str") == "success"
            print(
                f"  {'✓' if ok else '✗'} {wf_path}: {status.get('status_str')} -> {outs}"
            )
            return outs if ok else None
        time.sleep(2)
    print(f"  ✗ {wf_path}: timed out after {timeout}s")
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("workflows", nargs="+")
    ap.add_argument("--host", default=os.environ.get("COMFYUI_HOST", "127.0.0.1:8188"))
    ap.add_argument("--timeout", type=int, default=600)
    args = ap.parse_args()
    failed = [wf for wf in args.workflows if run(args.host, wf, args.timeout) is None]
    if failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
