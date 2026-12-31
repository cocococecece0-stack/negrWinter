"""Audit the reused plates in the checkout where Godot imported them."""
from collections import Counter
import re
from pathlib import Path

plates = ["architecture_identity/orders_*", "pbr_refinement/*", "streets/snow_01_*", "streets/power_box_01_*_1k.jpg",
          "noctis/guild_*", "blue_metal_plate_diff_1k.jpg", "blue_metal_plate_nor_gl_1k.jpg", "architecture/blue_metal_plate_arm_*",
          "xinhai_facades/windows.png"]
counts = Counter()
errors = []
for pattern in plates:
    files = sorted(Path("assets").glob(pattern + ".import"))
    if not files:
        errors.append(f"no source matched {pattern}")
    for meta in files:
        src = meta.with_suffix("")
        text = meta.read_text()
        formats = dict(re.findall(r'^path\.(\w+)="res://([^"]+)"', text, re.M))
        normal = "_nor_gl" in src.name
        counts["total"] += 1
        counts["normals"] += normal
        counts["mips"] += "mipmaps/generate=true" in text
        counts.update(formats.keys())
        if not src.is_file() or f'source_file="res://{src}"' not in text:
            errors.append(f"bad source {src}")
        if not (formats.keys() & {"bptc", "s3tc"} and formats.keys() & {"astc", "etc2"}):
            errors.append(f"platform variants {src}")
        if "mipmaps/generate=true" not in text:
            errors.append(f"mipmaps {src}")
        if normal and "compress/normal_map=1" not in text:
            errors.append(f"normal import setting {src}")
        for key, path in formats.items():
            cached = Path(path)
            if cached.is_file() and cached.stat().st_size > 0:
                counts["imported"] += 1
            else:
                errors.append(f"not imported {key} {src}")
for f in ("native/architecture_identity/order.gdshaderinc", "native/pbr_refinement/sections.gdshaderinc"):
    shader = Path(f).read_text()
    for name, hint in re.findall(r"uniform sampler2D (\w+)\s*:\s*([^;]+)", shader):
        if "normal" in name and "hint_normal" not in hint:
            errors.append(f"normal sampler {name}")
        if "orm" in name and "source_color" in hint:
            errors.append(f"sRGB data sampler {name}")
        if "colour" in name or "base" in name:
            if "source_color" not in hint:
                errors.append(f"missing sRGB {name}")
        counts["aniso"] += "mipmap_anisotropic" in hint
        counts["samplers"] += 1
print(dict(counts))
for e in errors:
    print(e)
if errors:
    raise SystemExit(1)
