"""Read-only candidate split for the coordinator. Run from an imported checkout.

A zone tag is attribution for accounting, never permission to omit a file.
Dynamic paths and opaque binary scenes remain bundled pending adaptation.
"""
import argparse
import collections
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

GROUPS = {
    "city_morozov": ("morozov", "north/", "severnaya/"),
    "city_aurelia": ("aurelia",),
    "city_xinhai": ("xinhai", "shipyard/"),
    "city_noctis": ("noctis/",),
    "corridors": ("country/",),
    "atlas": ("detail/", "scans/", "streetscape/", "venice_sunset"),
    "audio_extra": ("audio/cinematics_v2/",),
    "pc_ultra": ("pc_ultra/",),
    "core_shared": (),
}
PILOT = {
    "assets/country/biomes/dark_rock_02_Diffuse.jpg": "core_shared",
    "assets/country/biomes/dark_rock_02_nor_gl.jpg": "atlas",
}


def bucket(name):
    suffix = name.removeprefix("assets/")
    if "/pc/" in suffix or "/ultra/" in suffix:
        return "pc_ultra"
    return next((k for k, prefixes in GROUPS.items() if suffix.startswith(prefixes)), "core_shared")


def digest(src):
    with src.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def inventory():
    files = sorted(Path(p) for p in subprocess.check_output(
        ["git", "ls-files", "-z", "assets", "native", "platform"], text=True).split("\0") if p)
    direct = collections.defaultdict(set)
    dynamic = collections.Counter()
    for p in files:
        if p.suffix not in (".gd", ".tscn", ".tres", ".gdshader"):
            continue
        for line in p.read_text(encoding="utf-8").splitlines():
            for ref in re.findall(r'(?:preload\(|load\(|path=)\s*"([^"]+)"', line):
                if not ref.startswith("res://"):
                    if not ref.endswith((".res", ".jpg", ".glb", ".tres", ".png", ".hdr")):
                        continue
                    ref = "res://" + str((p.parent / ref).resolve().relative_to(Path.cwd()))
                if ref.endswith("/") or "%" in ref:
                    dynamic[str(p)] += 1
                else:
                    direct[ref[6:]].add(str(p))
    seen, uids, rows, errors = {}, {}, [], []
    totals = {k: dict(count=0, source=0, mobile=0, desktop=0) for k in GROUPS}
    kinds = collections.Counter()
    for sidecar in files:
        if sidecar.suffix != ".import":
            continue
        name = str(sidecar.with_suffix(""))
        text = sidecar.read_text(encoding="utf-8")
        uid = re.search(r'^uid="(.+)"', text, re.M)
        paths = {k.lstrip("."): v for k, v in re.findall(r'^path(\.\w+)?="res://([^"]+)"', text, re.M)}
        if not uid or uid[1] in uids or f'source_file="res://{name}"' not in text:
            errors.append(name + " UID or source conflict")
            continue
        uids[uid[1]] = name
        group = bucket(name)
        inputs = {}
        for kind, item in paths.items():
            path = Path(item)
            if ".." in path.parts or not item.startswith(".godot/imported/") or not path.is_file():
                errors.append(name + " missing remap " + item)
                continue
            if item in seen and seen[item] != name:
                errors.append(name + " destination collision")
            seen[item] = name
            inputs[kind] = dict(path=item, bytes=path.stat().st_size, sha256=digest(path))
            kinds[kind or "generic"] += 1
        row = dict(source=name, uid=uid[1], sha256=digest(Path(name)), group=group,
                   direct=sorted(direct[name]), remaps=inputs, bundled=True, pilot=PILOT.get(name))
        rows.append(row)
        total = totals[group]
        total["source"] += Path(name).stat().st_size
        total["count"] += 1
        for profile, choices in [("mobile", ("astc", "etc2", "")), ("desktop", ("bptc", "s3tc", ""))]:
            fmt = next((k for k in choices if k in inputs), None)
            if fmt is None:
                errors.append(name + " lacks " + profile)
            else:
                total[profile] += inputs[fmt]["bytes"]
    return dict(schema=1, engine=subprocess.check_output(["godot", "--version"], text=True).strip(),
                totals=totals, blobs=kinds, rows=rows, dynamic=dynamic, errors=errors)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, required=True)
    target = parser.parse_args().out
    data = inventory()
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(data, ensure_ascii=False, sort_keys=True, indent=1) + "\n")
    print("sources", len(data["rows"]), "literal consumers", sum(bool(r["direct"]) for r in data["rows"]),
          "formats", data["blobs"], "errors", len(data["errors"]))
    for error in data["errors"][:5]:
        print(error)
    sys.exit(bool(data["errors"]))
