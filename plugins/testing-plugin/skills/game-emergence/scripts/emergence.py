#!/usr/bin/env python3
"""Find effects in a game that only appear when two habits of play meet.

The game supplies a probe: a command that reads jobs as JSON lines on stdin and
writes one result line for each on stdout.

    job     {"habits": ["a", "b"], "seed": 3}
    result  {"habits": ["a", "b"], "seed": 3, "metrics": {"score": 4}, "events": {"fire": 2}}

"metrics" are numbers at the end of the run. "events" (optional) counts what
happened in it. Standard library only.

    emergence.py run --probe "CMD" --habits a,b,c --seeds 1-8 --out screen.jsonl
    emergence.py pairs screen.jsonl --save candidates.json
    emergence.py run --probe "CMD" --candidates candidates.json --seeds 101-124 --out fresh.jsonl
    emergence.py confirm fresh.jsonl --candidates candidates.json
    emergence.py room screen.jsonl --score score --by risk,crowd
"""

from __future__ import annotations

import argparse
import itertools
import json
import math
import random
import shlex
import statistics
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

Arm = tuple[str, ...]
Runs = dict[Arm, dict[int, dict]]

FLIPS = 20_000
KINDS = {
    "unlock": "neither does anything alone, together they do",
    "reversal": "together they do the opposite of what they do apart",
    "amplify": "together they do more than the sum",
    "cancel": "one undoes the other",
    "dampen": "together they do less than the sum",
    "overlap": "the second adds nothing to the first",
}


class InputError(Exception):
    """The input cannot give an answer; the message says what to fix."""


def parse_seeds(text: str) -> list[int]:
    """`1-4,9` gives [1, 2, 3, 4, 9]."""
    seeds: list[int] = []
    for part in text.split(","):
        first, _, last = part.partition("-")
        try:
            seeds.extend(range(int(first), int(last or first) + 1))
        except ValueError as e:
            raise InputError(
                f"--seeds takes numbers and ranges such as 1-8, not {text!r}"
            ) from e
    if not seeds or len(set(seeds)) != len(seeds):
        raise InputError(f"--seeds {text!r} is empty or names a seed twice")
    return seeds


def arms_for(pairs: list[Arm]) -> list[Arm]:
    """Everything a set of pairs is compared with: nothing, each habit alone, each pair."""
    habits = sorted({h for pair in pairs for h in pair})
    return [(), *((h,) for h in habits), *sorted({tuple(sorted(p)) for p in pairs})]


# --- run -------------------------------------------------------------------


def run_probe(command: str, jobs: list[dict]) -> list[dict]:
    if not jobs:
        return []
    done = subprocess.run(
        shlex.split(command),
        input="".join(json.dumps(j) + "\n" for j in jobs),
        capture_output=True,
        text=True,
        check=False,
    )
    if done.returncode != 0:
        raise InputError(
            f"the probe exited with {done.returncode}:\n{done.stderr.strip()[-2000:]}"
        )
    results = [parse_result(line) for line in done.stdout.splitlines() if line.strip()]
    asked = [key(j) for j in jobs]
    if [key(r) for r in results] != asked:
        raise InputError(
            f"the probe answered {len(results)} of {len(asked)} jobs, or in another order"
        )
    return results


def parse_result(line: str) -> dict:
    try:
        r = json.loads(line)
        metrics = {k: float(v) for k, v in r["metrics"].items()}
        events = {k: float(v) for k, v in r.get("events", {}).items()}
        out = {
            "habits": sorted(r["habits"]),
            "seed": int(r["seed"]),
            "metrics": metrics,
            "events": events,
        }
    except (ValueError, KeyError, TypeError, AttributeError) as e:
        raise InputError(f"not a result line ({e!r}): {line[:200]}") from e
    bad = [k for k, v in {**metrics, **events}.items() if not math.isfinite(v)]
    if bad:
        raise InputError(f"{', '.join(bad)} is not a finite number: {line[:200]}")
    return out


def key(job: dict) -> tuple[Arm, int]:
    return tuple(sorted(job["habits"])), job["seed"]


def cmd_run(a: argparse.Namespace) -> int:
    if a.candidates:
        saved = load_candidates(a.candidates)
        pairs = [tuple(c["pair"]) for c in saved["candidates"]]
        reused = set(parse_seeds(a.seeds)) & set(saved["seeds"])
        if reused:
            raise InputError(
                f"seeds {sorted(reused)} found the candidates; confirm on fresh ones"
            )
        if not pairs:
            raise InputError("no candidates to run")
    else:
        habits = [h.strip() for h in a.habits.split(",") if h.strip()]
        if len(habits) < 2 or len(set(habits)) != len(habits):
            raise InputError("--habits needs two or more different names")
        pairs = list(itertools.combinations(sorted(habits), 2))
    seeds = parse_seeds(a.seeds)
    jobs = [{"habits": list(arm), "seed": s} for arm in arms_for(pairs) for s in seeds]
    # Twice, in another process: a probe that is not repeatable cannot be measured in pairs.
    repeat = jobs[:: max(1, len(jobs) // 5)][:5]
    shards = [jobs[i :: a.jobs] for i in range(a.jobs)]
    print(f"JOBS={len(jobs)} SEEDS={len(seeds)} PROCESSES={a.jobs}", file=sys.stderr)
    with ThreadPoolExecutor(a.jobs + 1) as pool:
        again = pool.submit(run_probe, a.probe, repeat)
        results = [
            r
            for part in pool.map(lambda s: run_probe(a.probe, s), shards)
            for r in part
        ]
        second = again.result()
    first = {key(r): r for r in results}
    for r in second:
        if first[key(r)] != r:
            raise InputError(
                f"the same job gave two results: {r['habits']} seed {r['seed']}"
            )
    Path(a.out).write_text("".join(json.dumps(r) + "\n" for r in results))
    print(f"RUNS={len(results)}\nREPEATABLE=yes\nOUT={a.out}")
    return 0


# --- reading ---------------------------------------------------------------


def load_runs(path: str) -> Runs:
    runs: Runs = {}
    for line in Path(path).read_text().splitlines():
        if line.strip():
            r = parse_result(line)
            arm, seed = key(r)
            if seed in runs.setdefault(arm, {}):
                raise InputError(f"{arm} has seed {seed} twice in {path}")
            runs[arm][seed] = r
    if () not in runs:
        raise InputError(f"{path} has no run without habits to compare with")
    seeds = set(runs[()])
    for arm, by_seed in runs.items():
        if set(by_seed) != seeds:
            raise InputError(
                f"{'+'.join(arm)} was not run on the same seeds as the baseline"
            )
    if len(seeds) < 4:
        raise InputError(
            f"{len(seeds)} seeds are too few to tell an effect from luck; use 8"
        )
    return runs


def load_candidates(path: str) -> dict:
    try:
        saved = json.loads(Path(path).read_text())
        saved["candidates"], saved["seeds"]
    except (ValueError, KeyError, TypeError) as e:
        raise InputError(f"{path} was not written by `pairs --save` ({e!r})") from e
    return saved


def value(run: dict, name: str) -> float:
    """A metric, or `event:NAME`, which counts nothing when it did not happen."""
    if name.startswith("event:"):
        return run["events"].get(name[6:], 0.0)
    try:
        return run["metrics"][name]
    except KeyError as e:
        raise InputError(
            f"no metric {name!r}; there are {', '.join(run['metrics'])}"
        ) from e


def names_in(runs: Runs) -> list[str]:
    all_runs = [r for by_seed in runs.values() for r in by_seed.values()]
    metrics = {k for r in all_runs for k in r["metrics"]}
    events = {f"event:{k}" for r in all_runs for k in r["events"]}
    return sorted(metrics) + sorted(events)


def scale_of(runs: Runs, name: str) -> float:
    """How much the figure varies from seed to seed; 0 when it never moves at all."""
    spreads = [
        statistics.stdev(value(r, name) for r in runs[arm].values())
        for arm in runs
        if len(arm) < 2
    ]
    typical = statistics.median(spreads)
    if typical > 0:
        return typical
    return statistics.pstdev(
        value(r, name) for by_seed in runs.values() for r in by_seed.values()
    )


def distinct_seeds(runs: Runs) -> int:
    """Seeds whose baseline differs. Seeds that change nothing are one sample, not many."""
    return len(
        {
            json.dumps([r["metrics"], r["events"]], sort_keys=True)
            for r in runs[()].values()
        }
    )


def inert(runs: Runs) -> list[str]:
    """Habits whose runs equal the ones without them: the probe or the game never applied them."""

    def same(p: Arm, q: Arm) -> bool:
        return all(
            runs[p][s]["metrics"] == runs[q][s]["metrics"]
            and runs[p][s]["events"] == runs[q][s]["events"]
            for s in runs[p]
        )

    habits = sorted({h for arm in runs for h in arm})
    without = {
        h: [(arm, tuple(x for x in arm if x != h)) for arm in runs if h in arm]
        for h in habits
    }
    return [h for h in habits if all(q in runs and same(p, q) for p, q in without[h])]


# --- pairs -----------------------------------------------------------------


def classify(a: float, b: float, both: float, small: float) -> str:
    """Names what the pair does from the effect of each habit and of both, against the baseline."""
    alone = max(abs(a), abs(b))
    if alone < small:
        return "unlock"
    if abs(both) < small:
        return "cancel"
    # Each habit that does something alone pushed the other way.
    if all(x * both < 0 for x in (a, b) if abs(x) >= small):
        return "reversal"
    stronger = a if abs(a) >= abs(b) else b
    if abs(both - stronger) < small:
        return "overlap"
    return "amplify" if abs(both) > abs(a + b) and both * (a + b) > 0 else "dampen"


def measure(runs: Runs, pair: Arm, name: str, small: float) -> dict:
    """The interaction: what both do, less what each does alone, seed by seed."""
    base, a, b, both = runs[()], runs[pair[:1]], runs[pair[1:]], runs[pair]
    v = {s: tuple(value(arm[s], name) for arm in (base, a, b, both)) for s in base}
    gaps = [ab - x - y + o for o, x, y, ab in v.values()]
    effect = [statistics.fmean(x[i] - x[0] for x in v.values()) for i in (1, 2, 3)]
    mean = statistics.fmean(gaps)
    spread = statistics.stdev(gaps)
    t = (
        mean / (spread / math.sqrt(len(gaps)))
        if spread
        else math.copysign(math.inf, mean)
    )
    return {
        "pair": list(pair),
        "metric": name,
        "base": statistics.fmean(x[0] for x in v.values()),
        "a": effect[0],
        "b": effect[1],
        "both": effect[2],
        "extra": mean,
        "t": t if mean else 0.0,
        "gaps": gaps,
        "kind": classify(*effect, small),
    }


def interactions(runs: Runs, min_effect: float, min_t: float) -> list[dict]:
    found = []
    pairs = [arm for arm in runs if len(arm) == 2]
    for name in names_in(runs):
        scale = scale_of(runs, name)
        if scale == 0:
            continue
        for pair in pairs:
            m = measure(runs, pair, name, min_effect * scale)
            m["size"] = abs(m["extra"]) / scale
            if m["size"] >= min_effect and abs(m["t"]) >= min_t:
                found.append(m)
    return sorted(found, key=lambda m: -m["size"])


def num(x: float) -> str:
    return f"{x:,.0f}" if abs(x) >= 1000 else f"{x:.3g}"


def signed(x: float) -> str:
    return ("+" if x > 0 else "") + num(x)


def row(m: dict) -> str:
    a, b = m["pair"]
    return (
        f"| {a} + {b} | {m['metric']} | {m['kind']} | {num(m['base'])} | {signed(m['a'])} "
        f"| {signed(m['b'])} | {signed(m['both'])} | {m['size']:.1f} |"
    )


HEAD = (
    "| pair | figure | kind | baseline | first alone | second alone | both | size |\n"
    "| --- | --- | --- | --- | --- | --- | --- | --- |"
)


def cmd_pairs(a: argparse.Namespace) -> int:
    runs = load_runs(a.runs)
    pairs = [arm for arm in runs if len(arm) == 2]
    if not pairs:
        raise InputError("no pairs in the runs")
    found = interactions(runs, a.min_effect, a.min_t)
    if a.control and not any(a.control in p for p in pairs):
        raise InputError(f"the control {a.control!r} is in none of the pairs")
    false = [m for m in found if a.control in m["pair"]] if a.control else []
    shown = [m for m in found if m["kind"] != "overlap" and m not in false]
    # One candidate for each pair and kind, its largest: figures move together.
    best: dict[tuple, dict] = {}
    for m in shown:
        best.setdefault((*m["pair"], m["kind"]), m)
    top = list(best.values())[: a.top]
    tests = len(pairs) * len(names_in(runs))
    print(
        f"PAIRS={len(pairs)}\nTESTS={tests}\nINTERACTIONS={len(shown)}\nSHOWN={len(top)}"
    )
    print(f"OVERLAPS={sum(m['kind'] == 'overlap' for m in found)}")
    different = distinct_seeds(runs)
    print(f"DISTINCT_SEEDS={different} of {len(runs[()])}")
    if different == 1:
        print(
            "NOTE=every seed plays the same: exact for this start, and says nothing of others"
        )
    idle = [h for h in inert(runs) if h != a.control]
    if idle:
        print(f"INERT={','.join(idle)}")
    if a.control:
        mine = sum(a.control in p for p in pairs) * len(names_in(runs))
        print(f"CONTROL_HITS={len(false)} of {mine}")
    print(f"\n{HEAD}\n" + "\n".join(row(m) for m in top))
    print(
        "\nWhat each habit is connected to (pairs in which it changes what the other does):\n"
    )
    habits = sorted({h for p in pairs for h in p})
    links = {
        h: {x for m in shown if h in m["pair"] for x in m["pair"]} - {h} for h in habits
    }
    for h in sorted(habits, key=lambda h: (-len(links[h]), h)):
        if h != a.control:
            print(f"- {h}: {len(links[h])} of {len(habits) - 1 - bool(a.control)}")
    if a.save:
        keep = [{k: m[k] for k in ("pair", "metric", "kind", "extra")} for m in top]
        saved = {
            "seeds": sorted(runs[()]),
            "min_effect": a.min_effect,
            "candidates": keep,
        }
        Path(a.save).write_text(json.dumps(saved, indent=1) + "\n")
    return 0


# --- confirm ---------------------------------------------------------------


def flip_p(gaps: list[float], sign: float) -> float:
    """One-sided sign-flip test: how often luck alone gives a mean this far to that side."""
    seen = sum(gaps) * math.copysign(1, sign)
    slack = 1e-9 * sum(map(abs, gaps))
    if len(gaps) <= 14:
        signs = itertools.product((1, -1), repeat=len(gaps))
        sums = [sum(s * g for s, g in zip(f, gaps, strict=True)) for f in signs]
        return sum(x >= seen - slack for x in sums) / len(sums)
    rng = random.Random(0)
    hits = sum(
        sum(g if rng.random() < 0.5 else -g for g in gaps) >= seen - slack
        for _ in range(FLIPS)
    )
    return (hits + 1) / (FLIPS + 1)


def holm(ps: list[float]) -> list[float]:
    """p values adjusted for how many were tested."""
    out = [0.0] * len(ps)
    worst = 0.0
    for rank, i in enumerate(sorted(range(len(ps)), key=ps.__getitem__)):
        worst = max(worst, min(1.0, ps[i] * (len(ps) - rank)))
        out[i] = worst
    return out


def cmd_confirm(a: argparse.Namespace) -> int:
    runs = load_runs(a.runs)
    saved = load_candidates(a.candidates)
    reused = set(runs[()]) & set(saved["seeds"])
    if reused:
        raise InputError(
            f"seeds {sorted(reused)} found the candidates; confirm on fresh ones"
        )
    if distinct_seeds(runs) == 1:
        raise InputError(
            "every seed plays the same, so fresh ones prove nothing; vary the start"
        )
    measured = []
    for c in saved["candidates"]:
        pair = tuple(c["pair"])
        if pair not in runs:
            raise InputError(f"{' + '.join(pair)} was not run")
        scale = scale_of(runs, c["metric"])
        m = measure(runs, pair, c["metric"], saved["min_effect"] * scale)
        m["size"] = abs(m["extra"]) / scale if scale else 0.0
        m["p"] = flip_p(m["gaps"], c["extra"]) if scale else 1.0
        m["was"] = c["kind"]
        measured.append(m)
    for m, p in zip(measured, holm([m["p"] for m in measured]), strict=True):
        m["held"] = p <= a.alpha and m["size"] >= saved["min_effect"]
    held = [m for m in measured if m["held"]]
    print(f"CANDIDATES={len(measured)}\nCONFIRMED={len(held)}\n\n{HEAD}")
    print("\n".join(row(m) for m in sorted(held, key=lambda m: -m["size"])))
    changed = [m for m in held if m["kind"] != m["was"]]
    if changed:
        print("\nReal, but another kind than it looked at first:\n")
        for m in changed:
            print(
                f"- {' + '.join(m['pair'])}, {m['metric']}: {m['was']}, now {m['kind']}"
            )
    lost = [m for m in measured if not m["held"]]
    if lost:
        print("\nDid not hold on fresh seeds:\n")
        for m in lost:
            print(f"- {' + '.join(m['pair'])}, {m['metric']} ({m['was']})")
    return 0


# --- room ------------------------------------------------------------------


def cmd_room(a: argparse.Namespace) -> int:
    """How many clearly different ways of playing do about as well as the best one."""
    runs = load_runs(a.runs)
    by = [x.strip() for x in a.by.split(",") if x.strip()]
    by = [n for n in by if n != a.score]
    scale = {n: scale_of(runs, n) for n in [*by, a.score]}
    by = [n for n in by if scale[n] > 0]
    if not by:
        raise InputError("no figure to tell ways of playing apart by")
    mean = {
        arm: {
            n: statistics.fmean(value(r, n) for r in rs.values())
            for n in [*by, a.score]
        }
        for arm, rs in runs.items()
    }
    best = max(m[a.score] for m in mean.values())
    margin = a.margin if a.margin is not None else 0.5 * scale[a.score]
    viable = sorted(
        (arm for arm in mean if mean[arm][a.score] >= best - margin),
        key=lambda arm: (-mean[arm][a.score], arm),
    )

    def furthest(p: Arm, q: Arm) -> tuple[float, str]:
        return max((abs(mean[p][n] - mean[q][n]) / scale[n], n) for n in by)

    kept: list[Arm] = []
    for arm in viable:
        if all(furthest(arm, k)[0] >= a.apart for k in kept):
            kept.append(arm)
    print(
        f"ARMS={len(mean)}\nBEST={num(best)}\nVIABLE={len(viable)}\nDIFFERENT={len(kept)}\n"
    )
    for arm in kept:
        note = ""
        if arm != kept[0]:
            n = furthest(arm, kept[0])[1]
            note = f"; {n} {num(mean[arm][n])}, against {num(mean[kept[0]][n])} for the first"
        name = " + ".join(arm) or "(no habit)"
        print(f"- {name}: {a.score} {num(mean[arm][a.score])}{note}")
    return 0


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    sub = p.add_subparsers(required=True)
    r = sub.add_parser(
        "run", help="play every habit alone and in pairs on the same seeds"
    )
    r.add_argument("--probe", required=True, help="the game's probe command")
    which = r.add_mutually_exclusive_group(required=True)
    which.add_argument("--habits", help="comma-separated names")
    which.add_argument("--candidates", help="only the pairs `pairs --save` wrote")
    r.add_argument("--seeds", default="1-8")
    r.add_argument("--jobs", type=int, default=4, help="probe processes at once")
    r.add_argument("--out", required=True)
    r.set_defaults(func=cmd_run)
    s = sub.add_parser(
        "pairs", help="rank the pairs that do something neither does alone"
    )
    s.add_argument("runs")
    s.add_argument(
        "--min-effect", type=float, default=1.0, help="in seed-to-seed deviations"
    )
    s.add_argument("--min-t", type=float, default=4.0)
    s.add_argument("--top", type=int, default=20)
    s.add_argument(
        "--control", help="a habit that should not matter; its hits are false alarms"
    )
    s.add_argument("--save", help="write the candidates for `run` and `confirm`")
    s.set_defaults(func=cmd_pairs)
    c = sub.add_parser(
        "confirm", help="test the candidates on seeds that did not find them"
    )
    c.add_argument("runs")
    c.add_argument("--candidates", required=True)
    c.add_argument("--alpha", type=float, default=0.05)
    c.set_defaults(func=cmd_confirm)
    m = sub.add_parser("room", help="count the different ways of playing that do well")
    m.add_argument("runs")
    m.add_argument("--score", required=True, help="the metric a player tries to raise")
    m.add_argument(
        "--by", required=True, help="figures a player would tell styles apart by"
    )
    m.add_argument("--margin", type=float, help="how far below the best still counts")
    m.add_argument(
        "--apart", type=float, default=2.0, help="in seed-to-seed deviations"
    )
    m.set_defaults(func=cmd_room)
    a = p.parse_args(argv)
    if getattr(a, "jobs", 1) < 1:
        p.error("--jobs takes 1 or more")
    try:
        return a.func(a)
    except (InputError, OSError) as e:
        print(f"emergence: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
