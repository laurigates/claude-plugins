#!/usr/bin/env python3
"""Auto-arrange ComfyUI workflow nodes with a group-aware layered DAG layout."""

from __future__ import annotations

import argparse
import json
import math
import sys
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Callable

GROUP_PAD = 20
GROUP_TITLE = 34
# LiteGraph draws a node's title bar above pos[1]; size[1] is the body only.
NODE_TITLE_HEIGHT = 30.0
REROUTE_HEIGHT = 30.0
REROUTE_TYPES = ("Reroute (rgthree)", "Reroute")
NOTE_NEIGHBOR_LIMIT = 2000.0
SWEEP_PASSES = 12
SUPER_COL_GAP = 60.0
SUPER_ROW_GAP = 80.0


def title_height(node: dict[str, Any]) -> float:
    """Height of the title bar drawn above pos[1]; reroute nodes have none."""
    return 0.0 if node["type"] in REROUTE_TYPES else NODE_TITLE_HEIGHT


def effective_height(node: dict[str, Any]) -> float:
    """Height the node takes on screen, title bar included."""
    if node["type"] in REROUTE_TYPES:
        return REROUTE_HEIGHT
    # a collapsed node is only its title bar, whatever size[1] says
    if (node.get("flags") or {}).get("collapsed"):
        return NODE_TITLE_HEIGHT
    return NODE_TITLE_HEIGHT + float(node["size"][1])


def box_top(node: dict[str, Any]) -> float:
    """Top edge of the node on screen (its title bar, not pos[1])."""
    return float(node["pos"][1]) - title_height(node)


def place_box(node: dict[str, Any], x: float, top: float) -> None:
    """Set pos so the node's on-screen box starts at (x, top)."""
    node["pos"] = [x, top + title_height(node)]


def as_pair(value: Any) -> list[float]:
    """Read a pos/size saved as [x, y] or, in older files, {"0": x, "1": y}."""
    if isinstance(value, dict):
        value = [value["0"], value["1"]]
    return [float(value[0]), float(value[1])]


def link_ends(link: Any) -> tuple[Any, Any, Any]:
    """(link id, source node id, target node id) of a schema 0.4 or 1 link."""
    if isinstance(link, dict):
        return link["id"], link["origin_id"], link["target_id"]
    return link[0], link[1], link[3]


def node_in_group(node: dict[str, Any], group: dict[str, Any]) -> bool:
    """True if the center of node's on-screen box sits inside group bounds."""
    gx, gy, gw, gh = group["bounding"]
    cx = float(node["pos"][0]) + float(node["size"][0]) / 2
    cy = box_top(node) + effective_height(node) / 2
    return gx <= cx <= gx + gw and gy <= cy <= gy + gh


def build_group_membership(
    nodes: list[dict[str, Any]], groups: list[dict[str, Any]]
) -> dict[int, int]:
    """Map node id to group index using the original positions; tie-break to smallest area."""
    membership: dict[int, int] = {}
    for node in nodes:
        candidates: list[tuple[float, int]] = []
        for gi, group in enumerate(groups):
            if node_in_group(node, group):
                _, _, gw, gh = group["bounding"]
                candidates.append((gw * gh, gi))
        if candidates:
            candidates.sort()
            membership[node["id"]] = candidates[0][1]
    return membership


def absorb_singletons(
    membership: dict[int, int],
    dag_nodes: dict[int, dict[str, Any]],
    edges_in: dict[int, set[int]],
    edges_out: dict[int, set[int]],
    threshold: float = 2 / 3,
) -> int:
    """Assign ungrouped leaf nodes to a clearly dominant neighbor group.

    Single pass against original membership (no transitive absorption). A node is
    absorbed iff a single group claims at least `threshold` fraction of all its
    neighbors (grouped + ungrouped). Central hub nodes — whose connections fan out
    across many groups — stay as singletons by construction.
    """
    original = dict(membership)
    absorbed = 0
    for nid in dag_nodes:
        if nid in membership:
            continue
        all_neighbors = edges_in.get(nid, set()) | edges_out.get(nid, set())
        if not all_neighbors:
            continue
        votes: dict[int, int] = defaultdict(int)
        for nb in all_neighbors:
            if nb in original:
                votes[original[nb]] += 1
        if not votes:
            continue
        winner_gi, winner_votes = max(votes.items(), key=lambda kv: kv[1])
        if winner_votes / len(all_neighbors) >= threshold:
            membership[nid] = winner_gi
            absorbed += 1
    return absorbed


def build_dag(
    nodes: list[dict[str, Any]], links: list[Any]
) -> tuple[dict[int, dict[str, Any]], dict[int, set[int]], dict[int, set[int]]]:
    """Build node-id-keyed graph, excluding Note nodes which have no links."""
    dag_nodes = {n["id"]: n for n in nodes if n["type"] != "Note"}
    edges_in: dict[int, set[int]] = defaultdict(set)
    edges_out: dict[int, set[int]] = defaultdict(set)
    for link in links:
        _, src, dst = link_ends(link)
        if src in dag_nodes and dst in dag_nodes:
            edges_out[src].add(dst)
            edges_in[dst].add(src)
    return dag_nodes, edges_in, edges_out


def compute_layers(
    node_ids: set[int] | dict[int, Any],
    edges_in: dict[int, set[int]],
    edges_out: dict[int, set[int]],
) -> dict[int, int]:
    """Longest-path layering from sources; aborts on cycle."""
    ids = set(node_ids)
    layer: dict[int, int] = {}
    indegree = {
        nid: len({s for s in edges_in.get(nid, set()) if s in ids}) for nid in ids
    }
    ready = [nid for nid, d in indegree.items() if d == 0]
    for nid in ready:
        layer[nid] = 0
    processed = 0
    while ready:
        nid = ready.pop()
        processed += 1
        for succ in edges_out.get(nid, ()):
            if succ not in ids:
                continue
            cand = layer[nid] + 1
            if cand > layer.get(succ, -1):
                layer[succ] = cand
            indegree[succ] -= 1
            if indegree[succ] == 0:
                ready.append(succ)
    if processed != len(ids):
        leftover = [nid for nid, d in indegree.items() if d > 0]
        sys.exit(f"Cycle detected involving nodes {leftover[:8]}")
    return layer


def compute_layers_compact(
    node_ids: set[int] | dict[int, Any],
    edges_in: dict[int, set[int]],
    edges_out: dict[int, set[int]],
) -> dict[int, int]:
    """Median of earliest-possible and latest-possible layering.

    Spreads source nodes across columns near their consumers instead of piling
    every source into layer 0; same for sinks vs the rightmost column.
    """
    early = compute_layers(node_ids, edges_in, edges_out)
    if not early:
        return early
    max_layer = max(early.values())
    ids = set(node_ids)
    late: dict[int, int] = {}
    outdeg = {
        nid: len({s for s in edges_out.get(nid, set()) if s in ids}) for nid in ids
    }
    ready = [nid for nid, d in outdeg.items() if d == 0]
    for nid in ready:
        late[nid] = max_layer
    while ready:
        nid = ready.pop()
        for pred in edges_in.get(nid, ()):
            if pred not in ids:
                continue
            cand = late[nid] - 1
            if cand < late.get(pred, max_layer + 1):
                late[pred] = cand
            outdeg[pred] -= 1
            if outdeg[pred] == 0:
                ready.append(pred)
    return {nid: (early[nid] + late[nid]) // 2 for nid in ids}


def order_within_layers(
    node_ids: set[int] | dict[int, Any],
    layer: dict[int, int],
    edges_in: dict[int, set[int]],
    edges_out: dict[int, set[int]],
    seed_y: Callable[[int], float] | None = None,
) -> dict[int, list[int]]:
    """Barycenter sweeps to reduce edge crossings; preserves user's vertical intent initially."""
    ids = set(node_ids)
    if seed_y is None:
        # default: read y from a dict-of-nodes if caller passed one
        if isinstance(node_ids, dict):
            node_map = node_ids

            def seed_y(nid: int) -> float:
                return float(node_map[nid]["pos"][1])
        else:

            def seed_y(nid: int) -> float:
                return 0.0

    by_layer: dict[int, list[int]] = defaultdict(list)
    for nid in ids:
        by_layer[layer[nid]].append(nid)
    for lst in by_layer.values():
        lst.sort(key=seed_y)

    def index_map(items: list[int]) -> dict[int, int]:
        return {nid: i for i, nid in enumerate(items)}

    layers_sorted = sorted(by_layer)
    for sweep in range(SWEEP_PASSES):
        changed = False
        layer_order = layers_sorted if sweep % 2 == 0 else list(reversed(layers_sorted))
        for L in layer_order:
            if sweep % 2 == 0:
                neighbor_layer = L - 1
                neighbors_of = edges_in
            else:
                neighbor_layer = L + 1
                neighbors_of = edges_out
            if neighbor_layer not in by_layer:
                continue
            ref_idx = index_map(by_layer[neighbor_layer])
            cur_idx = index_map(by_layer[L])

            def bary(nid: int) -> float:
                ns = [n for n in neighbors_of.get(nid, ()) if n in ref_idx]
                if not ns:
                    return float(cur_idx[nid])
                return sum(ref_idx[n] for n in ns) / len(ns)

            new_order = sorted(by_layer[L], key=lambda n: (bary(n), cur_idx[n]))
            if new_order != by_layer[L]:
                changed = True
                by_layer[L] = new_order
        if not changed:
            break
    return dict(by_layer)


def _cluster_by_key(
    by_layer: dict[int, list[Any]],
    key_of: Callable[[Any], Any],
) -> dict[int, list[Any]]:
    """Re-permute each layer so nodes sharing a key are contiguous, ordering
    clusters by their members' median original index."""
    out: dict[int, list[Any]] = {}
    for L, ids in by_layer.items():
        idx = {nid: i for i, nid in enumerate(ids)}
        clusters: dict[Any, list[Any]] = defaultdict(list)
        for nid in ids:
            clusters[key_of(nid)].append(nid)

        def cluster_rank(k: Any) -> tuple[int, int]:
            members = clusters[k]
            sorted_idx = sorted(idx[m] for m in members)
            median = sorted_idx[len(members) // 2]
            # ungrouped (key=None) goes between groups based on its members' index
            return (median, 0 if k is None else 1)

        out[L] = []
        for k in sorted(clusters, key=cluster_rank):
            out[L].extend(clusters[k])
    return out


def layout_subgraph(
    sub_nodes: dict[Any, tuple[float, float]],
    sub_edges_in: dict[Any, set[Any]],
    sub_edges_out: dict[Any, set[Any]],
    seed_y: dict[Any, float],
    col_gap: float,
    row_gap: float,
    cohesion_key: Callable[[Any], Any] | None = None,
) -> tuple[dict[Any, tuple[float, float]], float, float, int]:
    """Lay out a subgraph; return (id -> (x, y)), content_w, content_h, n_layers.

    Each layer's column is vertically centered so short columns float to the
    midline rather than top-aligning at y=0. If `cohesion_key` is supplied,
    nodes sharing a key are clustered contiguously within each layer (preserving
    barycenter ordering inside each cluster).
    """
    if not sub_nodes:
        return {}, 0.0, 0.0, 0
    layer = compute_layers_compact(sub_nodes, sub_edges_in, sub_edges_out)
    by_layer = order_within_layers(
        sub_nodes,
        layer,
        sub_edges_in,
        sub_edges_out,
        seed_y=lambda nid: seed_y.get(nid, 0.0),
    )
    if cohesion_key is not None:
        by_layer = _cluster_by_key(by_layer, cohesion_key)
    layers_sorted = sorted(by_layer)
    col_w = {L: max(sub_nodes[i][0] for i in by_layer[L]) for L in layers_sorted}
    col_h = {
        L: sum(sub_nodes[i][1] for i in by_layer[L]) + (len(by_layer[L]) - 1) * row_gap
        for L in layers_sorted
    }
    content_h = max(col_h.values())
    col_x: dict[int, float] = {}
    x = 0.0
    for L in layers_sorted:
        col_x[L] = x
        x += col_w[L] + col_gap
    content_w = x - col_gap

    pos: dict[Any, tuple[float, float]] = {}
    for L in layers_sorted:
        y = (content_h - col_h[L]) / 2.0
        for nid in by_layer[L]:
            pos[nid] = (col_x[L], y)
            y += sub_nodes[nid][1] + row_gap
    return pos, content_w, content_h, len(layers_sorted)


@dataclass
class Super:
    sid: str
    member_ids: list[int]
    member_offsets: dict[int, tuple[float, float]] = field(default_factory=dict)
    content_w: float = 0.0
    content_h: float = 0.0


def build_supers(
    dag_nodes: dict[int, dict[str, Any]],
    membership: dict[int, int],
    edges_in: dict[int, set[int]],
    edges_out: dict[int, set[int]],
    col_gap: float,
    row_gap: float,
) -> tuple[dict[str, Super], dict[int, str]]:
    """Inner layout per group; singleton supers for ungrouped nodes."""
    supers: dict[str, Super] = {}
    super_of: dict[int, str] = {}

    members_by_group: dict[int, list[int]] = defaultdict(list)
    for nid in dag_nodes:
        gi = membership.get(nid)
        if gi is not None:
            members_by_group[gi].append(nid)

    for gi, ids in members_by_group.items():
        sid = f"g{gi}"
        sub_nodes = {
            nid: (float(dag_nodes[nid]["size"][0]), effective_height(dag_nodes[nid]))
            for nid in ids
        }
        ids_set = set(ids)
        sub_in = {
            nid: {s for s in edges_in.get(nid, set()) if s in ids_set} for nid in ids
        }
        sub_out = {
            nid: {d for d in edges_out.get(nid, set()) if d in ids_set} for nid in ids
        }
        seed_y = {nid: float(dag_nodes[nid]["pos"][1]) for nid in ids}
        offsets, w, h, _ = layout_subgraph(
            sub_nodes, sub_in, sub_out, seed_y, col_gap, row_gap
        )
        supers[sid] = Super(
            sid=sid,
            member_ids=list(ids),
            member_offsets=offsets,
            content_w=w,
            content_h=h,
        )
        for nid in ids:
            super_of[nid] = sid

    for nid, n in dag_nodes.items():
        if nid in super_of:
            continue
        sid = f"n{nid}"
        w = float(n["size"][0])
        h = effective_height(n)
        supers[sid] = Super(
            sid=sid,
            member_ids=[nid],
            member_offsets={nid: (0.0, 0.0)},
            content_w=w,
            content_h=h,
        )
        super_of[nid] = sid

    return supers, super_of


def break_cycles_dfs(
    nodes: list[str], edges_out: dict[str, set[str]]
) -> set[tuple[str, str]]:
    """DFS feedback arc set; supers can be cyclic even when nodes form a DAG."""
    WHITE, GRAY = 0, 1
    color = {n: WHITE for n in nodes}
    drop: set[tuple[str, str]] = set()
    for start in nodes:
        if color[start] != WHITE:
            continue
        stack: list[tuple[str, list[str]]] = [
            (start, sorted(edges_out.get(start, set())))
        ]
        color[start] = GRAY
        while stack:
            u, succs = stack[-1]
            if not succs:
                color[u] = 2
                stack.pop()
                continue
            v = succs.pop()
            if color[v] == WHITE:
                color[v] = GRAY
                stack.append((v, sorted(edges_out.get(v, set()))))
            elif color[v] == GRAY:
                drop.add((u, v))
    return drop


def layout_groups(
    dag_nodes: dict[int, dict[str, Any]],
    membership: dict[int, int],
    edges_in: dict[int, set[int]],
    edges_out: dict[int, set[int]],
    col_gap: float,
    row_gap: float,
) -> tuple[dict[str, Super], int, int, int]:
    """Two-level group-aware layout. Mutates dag_nodes positions."""
    supers, super_of = build_supers(
        dag_nodes,
        membership,
        edges_in,
        edges_out,
        col_gap,
        row_gap,
    )

    super_in: dict[str, set[str]] = defaultdict(set)
    super_out: dict[str, set[str]] = defaultdict(set)
    for src, dsts in edges_out.items():
        s_src = super_of[src]
        for dst in dsts:
            s_dst = super_of[dst]
            if s_src != s_dst:
                super_out[s_src].add(s_dst)
                super_in[s_dst].add(s_src)

    drop = break_cycles_dfs(list(supers.keys()), super_out)
    for s, t in drop:
        super_out[s].discard(t)
        super_in[t].discard(s)

    super_sizes = {sid: (s.content_w, s.content_h) for sid, s in supers.items()}
    median_y: dict[str, float] = {}
    for sid, s in supers.items():
        ys = sorted(float(dag_nodes[nid]["pos"][1]) for nid in s.member_ids)
        median_y[sid] = ys[len(ys) // 2] if ys else 0.0

    super_pos, _, _, n_outer_layers = layout_subgraph(
        super_sizes,
        super_in,
        super_out,
        median_y,
        SUPER_COL_GAP,
        SUPER_ROW_GAP,
    )

    for sid, s in supers.items():
        sx, sy = super_pos[sid]
        for nid, (ox, oy) in s.member_offsets.items():
            place_box(dag_nodes[nid], sx + ox, sy + oy)

    n_groups = sum(1 for sid in supers if sid.startswith("g"))
    n_singletons = sum(1 for sid in supers if sid.startswith("n"))
    return supers, n_groups, n_singletons, n_outer_layers


def assign_positions_flat(
    dag_nodes: dict[int, dict[str, Any]],
    edges_in: dict[int, set[int]],
    edges_out: dict[int, set[int]],
    col_gap: float,
    row_gap: float,
    membership: dict[int, int] | None = None,
) -> int:
    """Single-level layered layout. If `membership` is given, group members
    cluster contiguously within each layer (cohesion mode)."""
    sub_nodes = {
        nid: (float(n["size"][0]), effective_height(n)) for nid, n in dag_nodes.items()
    }
    seed_y = {nid: float(n["pos"][1]) for nid, n in dag_nodes.items()}
    cohesion_key = (lambda nid: membership.get(nid)) if membership else None
    pos, _, _, n_layers = layout_subgraph(
        sub_nodes,
        edges_in,
        edges_out,
        seed_y,
        col_gap,
        row_gap,
        cohesion_key=cohesion_key,
    )
    for nid, (x, y) in pos.items():
        place_box(dag_nodes[nid], x, y)
    return n_layers


def place_notes(
    all_nodes: list[dict[str, Any]],
    dag_nodes: dict[int, dict[str, Any]],
    original_pos: dict[int, tuple[float, float]],
    row_gap: float,
    col_gap: float,
) -> None:
    """Park each Note above its original nearest neighbor; isolated ones go to a left margin."""
    notes = [n for n in all_nodes if n["type"] == "Note"]
    if not notes:
        return
    note_ids = {n["id"] for n in notes}
    candidates = [n for n in all_nodes if n["id"] not in note_ids]

    if dag_nodes:
        min_x = min(float(n["pos"][0]) for n in dag_nodes.values())
    else:
        min_x = 0.0

    stack_offsets: dict[int, int] = defaultdict(int)
    for note in notes:
        ox, oy = original_pos[note["id"]]
        oy -= title_height(note)
        ow = float(note["size"][0])
        oh = effective_height(note)
        ocx, ocy = ox + ow / 2, oy + oh / 2

        best: tuple[float, dict[str, Any]] | None = None
        for cand in candidates:
            cx0, cy0 = original_pos[cand["id"]]
            cy0 -= title_height(cand)
            cw = float(cand["size"][0])
            ch = effective_height(cand)
            ccx, ccy = cx0 + cw / 2, cy0 + ch / 2
            d = math.hypot(ccx - ocx, ccy - ocy)
            if best is None or d < best[0]:
                best = (d, cand)

        if best is None or best[0] >= NOTE_NEIGHBOR_LIMIT:
            place_box(note, min_x - col_gap - ow, 0.0)
            continue

        buddy = best[1]
        bx, by = float(buddy["pos"][0]), box_top(buddy)
        depth = stack_offsets[buddy["id"]]
        stack_offsets[buddy["id"]] += 1
        place_box(note, bx, by - (oh + row_gap) * (depth + 1))


def recompute_groups(workflow: dict[str, Any], membership: dict[int, int]) -> int:
    """Resize each group's bounding to wrap its members; returns count touched."""
    groups = workflow["groups"]
    nodes = workflow["nodes"]
    members_by_group: dict[int, list[dict[str, Any]]] = defaultdict(list)
    for n in nodes:
        gi = membership.get(n["id"])
        if gi is not None:
            members_by_group[gi].append(n)
    touched = 0
    for gi, group in enumerate(groups):
        members = members_by_group.get(gi, [])
        if not members:
            continue
        xs = [float(n["pos"][0]) for n in members]
        ys = [box_top(n) for n in members]
        x2s = [float(n["pos"][0]) + float(n["size"][0]) for n in members]
        y2s = [box_top(n) + effective_height(n) for n in members]
        group["bounding"] = [
            min(xs) - GROUP_PAD,
            min(ys) - GROUP_PAD - GROUP_TITLE,
            max(x2s) - min(xs) + 2 * GROUP_PAD,
            max(y2s) - min(ys) + 2 * GROUP_PAD + GROUP_TITLE,
        ]
        touched += 1
    return touched


def move_reroutes(
    workflow: dict[str, Any], original_pos: dict[int, tuple[float, float]]
) -> int:
    """Shift each link reroute point by the mean move of the nodes it connects.

    These are points on a link (`extra.reroutes`, or `reroutes` in schema 1), not
    nodes. Left in place they drag every link back to where the graph used to be.
    """
    extra = workflow.get("extra") or {}
    reroutes = workflow.get("reroutes") or extra.get("reroutes") or []
    pos = {n["id"]: n["pos"] for n in workflow["nodes"]}
    ends = {lid: (a, b) for lid, a, b in map(link_ends, workflow.get("links") or [])}
    moved = 0
    for reroute in reroutes:
        ids = [
            nid
            for lid in reroute.get("linkIds") or []
            for nid in ends.get(lid, ())
            if nid in pos
        ]
        if not ids:
            continue
        x, y = as_pair(reroute["pos"])
        dx = sum(float(pos[i][0]) - original_pos[i][0] for i in ids) / len(ids)
        dy = sum(float(pos[i][1]) - original_pos[i][1] for i in ids) / len(ids)
        reroute["pos"] = [x + dx, y + dy]
        moved += 1
    return moved


def verify_no_overlap(nodes: list[dict[str, Any]]) -> list[tuple[int, int]]:
    """Return list of overlapping (id_a, id_b) pairs after layout; empty if clean."""
    rects = []
    for n in nodes:
        x, y = float(n["pos"][0]), box_top(n)
        w = float(n["size"][0])
        h = effective_height(n)
        rects.append((n["id"], x, y, x + w, y + h))
    overlaps: list[tuple[int, int]] = []
    for i in range(len(rects)):
        ia, ax1, ay1, ax2, ay2 = rects[i]
        for j in range(i + 1, len(rects)):
            ib, bx1, by1, bx2, by2 = rects[j]
            if ax1 < bx2 and bx1 < ax2 and ay1 < by2 and by1 < ay2:
                overlaps.append((ia, ib))
    return overlaps


def main() -> None:
    p = argparse.ArgumentParser(description="Auto-layout ComfyUI workflow JSON.")
    p.add_argument("input", type=Path, metavar="INPUT")
    out = p.add_mutually_exclusive_group()
    out.add_argument("-o", "--output", type=Path)
    out.add_argument("--in-place", action="store_true")
    p.add_argument("--col-gap", type=float, default=40.0)
    p.add_argument("--row-gap", type=float, default=20.0)
    p.add_argument(
        "--no-groups",
        action="store_true",
        help="Skip the group bounding-box recompute step.",
    )
    p.add_argument(
        "--no-absorb",
        action="store_true",
        help="Disable singleton absorption (keep nodes outside their authored group separate).",
    )
    p.add_argument(
        "--no-cohesion",
        action="store_true",
        help="Don't bias within-layer ordering toward keeping group members contiguous.",
    )
    p.add_argument(
        "--strict-groups",
        action="store_true",
        help="Use two-level layout where each group becomes its own bounded super-node region. "
        "Looser packing but stronger visual separation between groups.",
    )
    p.add_argument("--quiet", action="store_true")
    p.add_argument("--verify", action="store_true")
    args = p.parse_args()

    if not args.input.is_file():
        sys.exit(f"Not a file: {args.input}")

    if args.in_place:
        out_path = args.input
    elif args.output is not None:
        out_path = args.output
    else:
        out_path = args.input.with_name(f"{args.input.stem}-laidout.json")

    with args.input.open("r", encoding="utf-8") as f:
        workflow = json.load(f)

    nodes = workflow["nodes"]
    links = workflow.get("links") or []
    groups = workflow.get("groups") or []

    for n in nodes:
        n["pos"] = as_pair(n["pos"])
        if isinstance(n["size"], dict):
            n["size"] = as_pair(n["size"])

    original_pos = {n["id"]: (float(n["pos"][0]), float(n["pos"][1])) for n in nodes}
    membership = build_group_membership(nodes, groups)

    dag_nodes, edges_in, edges_out = build_dag(nodes, links)

    n_absorbed = 0
    if not args.no_absorb and groups:
        n_absorbed = absorb_singletons(membership, dag_nodes, edges_in, edges_out)

    use_strict = args.strict_groups and len(groups) > 0
    if use_strict:
        supers, n_groups, n_singletons, n_outer_layers = layout_groups(
            dag_nodes,
            membership,
            edges_in,
            edges_out,
            args.col_gap,
            args.row_gap,
        )
        n_supers = len(supers)
        n_layers = 0
    else:
        cohesion_membership = None if args.no_cohesion else membership
        n_layers = assign_positions_flat(
            dag_nodes,
            edges_in,
            edges_out,
            args.col_gap,
            args.row_gap,
            cohesion_membership,
        )
        n_supers = n_groups = n_singletons = n_outer_layers = 0

    place_notes(nodes, dag_nodes, original_pos, args.row_gap, args.col_gap)

    move_reroutes(workflow, original_pos)

    groups_touched = 0
    if not args.no_groups:
        groups_touched = recompute_groups(workflow, membership)

    if args.verify:
        bad = verify_no_overlap(nodes)
        if bad:
            sys.exit(f"Overlap detected: {bad[:5]}{'...' if len(bad) > 5 else ''}")

    with out_path.open("w", encoding="utf-8") as f:
        json.dump(workflow, f, indent=2, ensure_ascii=False)

    if not args.quiet:
        if use_strict:
            absorb_note = f" ({n_absorbed} absorbed)" if n_absorbed else ""
            print(
                f"{len(nodes)} nodes in {n_supers} supers "
                f"({n_groups} group + {n_singletons} singleton{absorb_note}), "
                f"{n_outer_layers} outer layers, "
                f"{groups_touched} groups recomputed -> {out_path}"
            )
        else:
            mode = "flat" if args.no_cohesion or not groups else "cohesion"
            absorb_note = f", {n_absorbed} absorbed" if n_absorbed else ""
            print(
                f"{len(nodes)} nodes ({mode}{absorb_note}), {n_layers} layers, "
                f"{groups_touched} groups recomputed -> {out_path}"
            )


if __name__ == "__main__":
    main()
