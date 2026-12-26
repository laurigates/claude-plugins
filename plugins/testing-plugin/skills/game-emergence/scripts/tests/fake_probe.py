"""A made-up game with known answers, as a probe for the tests of emergence.py."""

import json
import random
import sys

mode = sys.argv[1] if len(sys.argv) > 1 else ""

for line in sys.stdin:
    job = json.loads(line)
    has = set(job["habits"])
    rng = random.Random(0 if mode == "same" else job["seed"])
    noise = random.random() if mode == "random" else 0
    luck = rng.gauss(0, 1)
    spark, oil, water = "spark" in has, "oil" in has, "water" in has
    metrics = {
        # Oil and a spark: nothing alone, a fire together.
        "fire": 10 * (spark and oil) + rng.gauss(0, 1) + noise,
        # Two habits that only add up.
        "score": 5 * water + 4 * oil + luck,
        # A ceiling: either is enough.
        "full": min(6, 6 * water + 6 * spark + rng.random()),
        # One undoes the other.
        "wet": 8 * (water and not spark) + rng.gauss(0, 1),
    }
    print(
        json.dumps(
            {**job, "metrics": metrics, "events": {"blaze": 1} if spark and oil else {}}
        )
    )
