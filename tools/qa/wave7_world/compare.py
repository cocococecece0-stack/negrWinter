#!/usr/bin/env python3
"""Validate matched Godot samples before printing tab-separated measurements."""
import argparse
import csv
import json
import re
import sys
from pathlib import Path

ORDER = "north-courtyard-east station-side-street relay-long-axis exchange-other-avenue glass-city-panorama quay xinhai-east-bank canal-air m1 m2 r3".split()
FIXED = "point eye target far fov clock scale tiles terrain jobs pending resident outer shells far_anchor_m".split()
METRICS = "draws primitives shadow video rss_kib static_bytes".split()


def read(log, order):
    text = Path(log).read_text(encoding="utf-8")
    device = [s for s in text.splitlines() if s.startswith("DEVICE ")]
    rows = [json.loads(s[7:]) for s in text.splitlines() if s.startswith("SAMPLE ")]
    if (len(device) != 1 or re.search(r"ERROR|FAIL|leaked|still in use", text)
            or not text.strip().endswith(f"STREET_RUN count={len(order)} failed=false")
            or [v["point"] for v in rows] != order):
        raise SystemExit(f"{log}: incomplete, failed or out-of-order run")
    for v in rows:
        if v["jobs"] or v["pending"] or any(k not in v for k in METRICS) or v["draws"] <= 0:
            raise SystemExit(f"{log}: not a settled render: {v['point']}")
    return device[0], rows


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("before")
    parser.add_argument("after")
    parser.add_argument("--mobile", action="store_true")
    args = parser.parse_args()
    order = "north-courtyard-east exchange-other-avenue quay xinhai-east-bank m1".split() if args.mobile else ORDER
    dev, before = read(args.before, order)
    dev2, after = read(args.after, order)
    if dev != dev2:
        raise SystemExit(f"Different renderers or extents: {dev} / {dev2}")
    method = " mobile " if args.mobile else " gl_compatibility "
    if method not in dev:
        raise SystemExit(f"Unexpected renderer: {dev}")
    data = []
    for a, b in zip(before, after):
        for k in FIXED:
            if a[k] != b[k]:
                raise SystemExit(f"{a['point']}: {k} {a[k]} != {b[k]}")
        data.append([a[k] for k in FIXED] + [v[k] for k in METRICS for v in (a, b)])
    print(dev, file=sys.stderr)
    out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    out.writerow(FIXED + [f"{k}_{p}" for k in METRICS for p in ("base", "candidate")])
    out.writerows(data)


if __name__ == "__main__":
    main()
