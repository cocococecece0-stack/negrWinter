#!/usr/bin/env python3
"""Cross-check the textures seen in the live material graph against Godot imports."""
from collections import Counter
from pathlib import Path
import hashlib
import re
import sys

root = Path(__file__).resolve().parents[3]
log = Path(sys.argv[1]).read_text(encoding="utf-8")
if "BOUND_PASS 43" not in log or re.search(r"FAIL|ERROR|leaked|still in use", log):
    raise SystemExit("Incomplete scene traversal")
rows = re.findall(r"^BOUND (\S+) (\d+x\d+) res://(assets/[^\n]+)$", log, re.MULTILINE)
if len(rows) != 43:
    raise SystemExit("Missing texture or unexpected runtime substitution")
formats = Counter()
print("source\tdimensions\tmobile\tdesktop\tsha256")
for path, size in sorted({(path, size) for slot, size, path in rows}):
    source = root / path
    meta = Path(str(source) + ".import").read_text(encoding="utf-8")
    if "mipmaps/generate=true" not in meta or "process/normal_map_invert_y=true" in meta:
        raise SystemExit("Check mipmaps / normal convention: " + path)
    dest = dict(re.findall(r'^path\.(\w+)="res://(\.godot/imported/[^"]+)"', meta, re.MULTILINE))
    mobile = "astc" if "astc" in dest else "etc2"
    desktop = "bptc" if "bptc" in dest else "s3tc"
    for fmt in (mobile, desktop):
        if fmt not in dest or not (root / dest[fmt]).is_file():
            raise SystemExit("Import missing: " + fmt + " " + path)
        formats[fmt] += 1
    print(path, size, mobile, desktop, hashlib.sha256(source.read_bytes()).hexdigest(), sep="\t")
print("MAPS_PASS", dict(formats), file=sys.stderr)
