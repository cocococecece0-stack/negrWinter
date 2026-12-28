"""Compare complete, like-for-like counters.gd runs, without reading any image."""
import csv
from pathlib import Path
from statistics import mean, median
import sys


def read(file):
    lines = Path(file).read_text().splitlines()
    assert not any("ERROR" in line for line in lines), file
    assert "THREE_CITY_COUNTERS_PASS" in lines, file
    config, = (s for s in lines if s.startswith("CONFIG "))
    data = {}
    for line in lines:
        if not line.startswith("SAMPLE "):
            continue
        _, key, calls, primitives, memory = line.split()
        assert key not in data
        data[key] = tuple(map(int, (calls, primitives, memory)))
        assert min(data[key]) > 0
    assert [sum(k.startswith(c) for k in data) for c in "MXN"] == [8, 8, 11]
    return config, data


def main(source, candidate, destination):
    config, before = read(source)
    other, after = read(candidate)
    assert config == other and list(before) == list(after)
    print(config)
    with Path(destination).open("w", newline="") as out:
        writer = csv.writer(out, lineterminator="\n")
        writer.writerow(["view"] + [metric + "_" + version
                        for metric in ("visible_draws", "primitives", "video_bytes")
                        for version in ("before", "after")])
        for k in before:
            writer.writerow([k] + [value for pair in zip(before[k], after[k]) for value in pair])
    for city in ("M", "X", "N", ""):
        keys = [k for k in before if k.startswith(city)]
        for name, records in [("before", before), ("after", after)]:
            calls, prim, memory = zip(*(records[k] for k in keys))
            print(city or "all", name, "n", len(keys), "draws med/max", median(calls), max(calls),
                  "mean primitives", round(mean(prim), 2),
                  "video MiB med/max", *(round(f(memory)/2**20, 3) for f in (median, max)))
    print("draw changes", {k: after[k][0]-v[0] for k, v in before.items() if after[k][0] != v[0]})


if __name__ == "__main__":
    main(*sys.argv[1:])
