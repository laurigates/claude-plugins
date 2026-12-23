#!/usr/bin/env python
"""Run ComfyUI workflow JSON(s) headlessly via the HTTP API.

Converts a saved UI-format workflow graph to the /prompt API format (the
frontend's graphToPrompt, reimplemented), queues it, and polls /history until
done. Prints the output filenames, or the node validation errors on failure.

Takes a UI-format workflow, or an API-format one (sent as it is). Handles the
things a naive converter gets wrong:
  * connection inputs vs widget inputs (resolved via /object_info)
  * widget values saved by name (`widgets_values_named`, or a `widgets_values`
    object), which win over the positional array as they do in the frontend
  * `control_after_generate` widgets (seed/noise_seed insert an EXTRA value in
    widgets_values that is NOT a node input — must be skipped)
  * bypassed nodes (mode 4): the node is dropped and each of its outputs passes
    through to a same-typed input (same slot index first, then the first match);
    muted nodes (mode 2) are dropped and nothing passes through

Refuses what it cannot convert instead of queueing wrong values: subgraph
instances, and nodes with inputs whose widgets depend on other values (dynamic
combo, autogrow, dynamic group, 3D viewport; core SaveVideo is one). Run those with
`comfy run --workflow <file> --wait` from comfy-cli.

Usage (from the ComfyUI install root, so relative workflow paths resolve;
the host defaults to $COMFYUI_HOST, else 127.0.0.1:8188):
    python3 comfy_run.py <workflow.json> [<workflow.json> ...]
    python3 comfy_run.py --host 127.0.0.1:8188 --timeout 600 wf.json
"""

import argparse
import json
import os
import time
import urllib.error
import urllib.request

WIDGET_TYPES = {"INT", "FLOAT", "STRING", "BOOLEAN", "COMBO"}
# Inputs that expand into further inputs or widgets the schema does not list
DYNAMIC_PREFIXES = ("COMFY_DYNAMIC", "COMFY_AUTOGROW", "LOAD_3D", "LOAD3D_")
FALLBACK_HINT = "run it with `comfy run --workflow <file> --wait` (comfy-cli) instead"
REROUTE_TYPES = {"Reroute", "Reroute (rgthree)"}  # frontend-only pass-throughs
SKIP_TYPES = {"Note", "MarkdownNote", "PrimitiveNode"} | REROUTE_TYPES
MUTED, BYPASSED = 2, 4
PRIMITIVE = object()  # resolve() marker: the link carries a PrimitiveNode value


def api(host, path, payload=None):
    url = f"http://{host}/api{path}"
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(
        url, data=data, headers={"Content-Type": "application/json"} if data else {}
    )
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read())


def is_widget(stype, opts):
    """Whether the frontend renders a widget (and so saves a value) for an input."""
    if opts.get("forceInput"):
        return False  # socket only: owns no widgets_values slot
    if opts.get("widgetType") or opts.get("socketless"):
        return True
    return isinstance(stype, list) or stype in WIDGET_TYPES


def is_api_format(wf):
    return "nodes" not in wf and all(
        isinstance(n, dict) and "class_type" in n for n in wf.values()
    )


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
        if n.get("mode") == MUTED:
            return None
        if n.get("mode") == BYPASSED:
            out_type = n["outputs"][slot]["type"]
            inputs = n.get("inputs", [])
            for inp in inputs[slot : slot + 1] + inputs:
                if inp.get("type") == out_type and inp.get("link") is not None:
                    return resolve(*linkmap[inp["link"]])
            return None
        return (node_id, slot)

    subgraphs = {
        sg["id"] for sg in (wf.get("definitions") or {}).get("subgraphs") or []
    }
    prompt = {}
    for n in nodes:
        if n.get("mode") in (MUTED, BYPASSED) or n["type"] in SKIP_TYPES:
            continue
        if n["type"] in subgraphs:
            raise SystemExit(f"node {n['id']} is a subgraph; {FALLBACK_HINT}")
        if n["type"] not in oinfo:
            raise SystemExit(f"node type not registered: {n['type']} (id {n['id']})")
        info = oinfo[n["type"]]
        spec = info["input"]
        defs = {**spec.get("required", {}), **spec.get("optional", {})}
        # input_order sits beside "input"; without it, dict insertion order
        # (which ComfyUI preserves from INPUT_TYPES) is the same.
        io = info.get("input_order") or {}
        order = (io.get("required") or list(spec.get("required", {}))) + (
            io.get("optional") or list(spec.get("optional", {}))
        )
        by_name = {inp["name"]: inp for inp in n.get("inputs", [])}
        wv = n.get("widgets_values") or []
        named = n.get("widgets_values_named") or {}
        if isinstance(wv, dict):
            named, wv = {**wv, **named}, []
        wi = 0
        inputs = {}
        for name in order:
            stype = defs[name][0]
            opts = (
                defs[name][1]
                if len(defs[name]) > 1 and isinstance(defs[name][1], dict)
                else {}
            )
            if isinstance(stype, str) and stype.startswith(DYNAMIC_PREFIXES):
                raise SystemExit(
                    f"node {n['id']} ({n['type']}): input {name!r} is {stype}, "
                    f"which this converter does not map; {FALLBACK_HINT}"
                )
            linked = by_name.get(name, {}).get("link") is not None
            if is_widget(stype, opts):
                # A widget converted to an input keeps its slot in
                # widgets_values, so it consumes that slot even when linked.
                if not linked:
                    # no saved value: the widget is newer than the file
                    choices = stype if isinstance(stype, list) else opts.get("options")
                    default = opts.get("default", (choices or [None])[0])
                    value = named.get(name, wv[wi] if wi < len(wv) else default)
                    # a bare list would read as a [node_id, slot] link
                    if isinstance(value, list):
                        value = {"__value__": value}
                    if value is not None:
                        inputs[name] = value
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
    with open(wf_path) as f:
        wf = json.load(f)
    prompt = wf if is_api_format(wf) else graph_to_api(wf, api(host, "/object_info"))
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
