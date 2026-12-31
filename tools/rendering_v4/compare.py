"""Compare two production paired.gd runs. Read counters, never images."""
import argparse
import json
from pathlib import Path

KEYS = "engine device driver profile size scale msaa hud point state hour position look fov sim_tick clock_sec".split()
METRICS = "draws prim shadows rss vram draw_us".split()


def read(path):
    lines = path.read_text().splitlines()
    fail = [line for line in lines if "ERROR:" in line or "Leak" in line]
    if fail or lines.count("PAIRED_PASS") != 1:
        raise ValueError((path, fail[:2], "incomplete or dirty run"))
    rows = [json.loads(line[4:]) for line in lines if line.startswith("RV4 ")]
    if len(rows) != 15 or len({(r["point"], r["state"]) for r in rows}) != len(rows):
        raise ValueError((path, "need the full 15 unique samples"))
    for row in rows:
        if row["front"] != row["state"] or min(row[k] for k in METRICS if k != "shadows") <= 0:
            raise ValueError((path, row["point"], "invalid counters or front"))
    return rows


def paired(before, after):
    yield "| Точка | Пресет | Calls | Примитивы | Тени, прим. | RSS МиБ | VRAM МиБ | Draw+sync мс |"
    yield "|---|---|---:|---:|---:|---:|---:|---:|"
    for a, b in zip(before, after):
        diff = {k: [a[k], b[k]] for k in KEYS if a[k] != b[k]}
        if diff:
            raise ValueError((a["point"], "unmatched views", diff))
        values = []
        for metric in METRICS:
            pair = [a[metric], b[metric]]
            if metric in ("rss", "vram"):
                pair = [f"{v/1048576:.1f}" for v in pair]
            elif metric == "draw_us":
                pair = [f"{v/1000:.1f}" for v in pair]
            values.append(" → ".join(map(str, pair)))
        yield "| " + " | ".join([a["point"], a["state"], *values]) + " |"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    args = parser.parse_args()
    print("\n".join(paired(read(args.before), read(args.after))))
