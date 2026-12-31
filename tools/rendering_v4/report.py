"""Combine successful runs only. Do not compare across cameras, inputs or drivers."""
import argparse
import csv
import json
import math
from pathlib import Path
from statistics import median

GROUPS = ("north,shield", "exchange,puddle,skyline", "canal,water", "arches,bridge", "gate", "ride")
PAIRED = ("engine", "device", "method", "size", "seed", "point", "hour", "state", "frame",
          "position", "look", "fov", "speed", "sweep", "msaa", "scale", "driver", "omit", "debug")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def read(folder, case, backend, mode):
    stem = folder / f"{case}-{backend}-{mode}--"
    data = stem.with_suffix(".log").read_text()
    require("ROUTE_OK" in data and "ERROR:" not in data and "Killed" not in data, stem)
    with stem.with_suffix(".csv").open() as f:
        rows = list(csv.DictReader(f))
    logs = [json.loads(s[4:]) for s in data.splitlines() if s.startswith("RV4 ")]
    require(len(logs) == len(rows) and rows, stem)
    for r, original in zip(rows, logs):
        require(all(("" if v is None else str(v)) == r[k] for k, v in original.items()), f"stale csv {stem}")
        require(r["variant"] == mode and r["method"] == backend and not r["debug"] and not r["omit"], stem)
    layers = [dict(backend=backend, **json.loads(s[6:])) for s in data.splitlines() if s.startswith("LAYER ")]
    return rows, layers


def save(folder, name, rows):
    cols = dict.fromkeys(k for row in rows for k in row)
    with (folder / name).open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols, lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def summary(rows):
    for point in dict.fromkeys(r["point"] for r in rows):
        group = [r for r in rows if r["point"] == point and int(r["frame"]) >= 0]
        def values(col):
            return sorted(int(r[col]) for r in group)
        def high(col):
            return max(values(col))
        wall = values("draw_us")
        yield dict(point=point, variant=group[0]["variant"], n=len(group), draws=high("draws"),
                   prim=high("prim"), shadow_prim=high("shadows"), vram_mib=round(high("vram")/2**20, 2),
                   rss_mib=round(high("rss")/2**20, 2), step_median_us=median(values("step_us")),
                   draw_median_ms=round(median(wall)/1000, 2),
                   draw_p99_ms=round(wall[math.ceil(len(wall)*.99)-1]/1000,2),
                   draw_p95_ms=round(wall[math.ceil(len(wall)*.95)-1]/1000, 2),
                   transition_max_ms=max([int(r["draw_us"])/1000 for r in rows
                                          if r["point"] == point and r["frame"] == "-1"], default=""))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--groups", default=":".join(GROUPS))
    parser.add_argument("--backend", default="mobile", choices=("mobile","forward_plus","gl_compatibility"))
    parser.add_argument("--pc", action="store_true")
    args = parser.parse_args()
    records, costs, totals = [], [], []
    for case in args.groups.split(":"):
        a, _ = read(args.folder, case, args.backend, "base")
        b, layers = read(args.folder, case, args.backend, "v4")
        require(len(a) == len(b), case)
        for x, y in zip(a, b):
            for key in PAIRED:
                require(x[key] == y[key], (case, key, x[key], y[key]))
        for take in [a, b]:
            if case in ("ride","saloon"):
                first = [r for r in take if r["point"] == "ride" and int(r["frame"])%4==3]
                second = [r for r in take if r["point"] == "replay"]
                require(len(first) == len(second) == 7, case)
                for x, y in zip(first, second):
                    for key in set(PAIRED) - {"point","frame"}:
                        require(x[key] == y[key], ("replay", key, x[key], y[key]))
            records.extend(take)
            totals.extend(summary(take))
        costs.extend(layers)
    if args.pc:
        pc, layers = read(args.folder, "water", "forward_plus", "v4")
        records.extend(pc)
        costs.extend(layers)
    args.out.mkdir(parents=True, exist_ok=True)
    save(args.out, "measurements.csv", records)
    save(args.out,args.backend+".csv",totals)
    if costs:
        save(args.out, "layers.csv", costs)
    print(f"{len(records)} samples, {len(costs)} layer probes, {len(totals)//2} matched {args.backend} paths")


if __name__ == "__main__":
    main()
