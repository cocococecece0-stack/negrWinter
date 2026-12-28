"""Validate pairs and tabulate native frame intervals. Input order is significant."""
import argparse
import csv
import json
import math
import statistics
import sys
from pathlib import Path


def parse(log: Path):
    lines = log.read_text().splitlines()
    errors = [line for line in lines if any(tag in line for tag in (
        "ERROR:", "ObjectDB instances leaked", "resources still in use at exit"))]
    if errors:
        raise ValueError(f"{log} failed: {errors[:3]}")
    context, = [json.loads(s.removeprefix("XH_CONTEXT ")) for s in lines if s.startswith("XH_CONTEXT ")]
    rows = [json.loads(s.removeprefix("XH_FRAME ")) for s in lines if s.startswith("XH_FRAME ")]
    if not rows or f"PASS: Xinhai surface captures {len(rows)}" not in lines:
        raise ValueError(f"Incomplete capture {log}")
    if len({row["view"] for row in rows}) != len(rows):
        raise ValueError(f"Duplicate camera in {log}")
    for row in rows:
        samples = row["frame_us"]
        if len(samples) != context["count"] or min(samples) <= 0 or row["draws"] <= 0:
            raise ValueError(f"Invalid measurements in {log}: {row['view']}")
    return context, rows


def metrics(row):
    samples = sorted(row["frame_us"])
    mib = 1024 ** 2
    return {
        "median_ms": round(statistics.median(samples) / 1000, 3),
        "p95_ms": samples[math.ceil(.95 * len(samples)) - 1] / 1000,
        **{key: row[key] for key in ("draws", "primitives", "shadow_draws", "shadow_primitives")},
        **{key + "_MiB": round(row[key + "_bytes"] / mib, 3)
           for key in ("video", "texture", "buffer", "static")},
    }


def pairs(before: Path, after: Path):
    ctx, old = parse(before)
    other, new = parse(after)
    if ctx != other:
        raise ValueError(f"Rendering settings differ: {ctx} vs {other}")
    if ctx["count"] < 20:
        print("Warning: fewer than 20 samples, p95 is the maximum", file=sys.stderr)
    for left, right in zip(old, new, strict=True):
        keys = ("view", "weather", "eye", "target")
        ident = {k: left[k] for k in keys}
        if any(left[k] != right[k] for k in keys):
            raise ValueError(f"View mismatch at {ident}")
        result = {"renderer": ctx["renderer"], **ident, "samples": ctx["count"]}
        a, b = metrics(left), metrics(right)
        for key in a:
            result[key + "_before"] = a[key]
            result[key + "_after"] = b[key]
        yield result


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("before", type=Path)
    ap.add_argument("after", type=Path)
    args = ap.parse_args()
    rows = list(pairs(args.before, args.after))
    output = csv.DictWriter(sys.stdout, fieldnames=rows[0], lineterminator="\n")
    output.writeheader()
    output.writerows(rows)
