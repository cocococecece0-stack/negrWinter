#!/usr/bin/env python3
"""Build editable, self-contained SVG texture sheets for Godot's normal VRAM importer.

Usage: python3 tools/morozov_facades/atlases.py --cache /absolute/external/path
Requires ImageMagick 7. The locked photos are used only at authoring time.
"""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import subprocess
import urllib.parse
import urllib.request

DEST = Path(__file__).resolve().parents[2] / "assets/morozov/facades"
SOURCES = json.loads((DEST / "SOURCES.json").read_text())


def source(cache, name, channel):
    info = SOURCES["sources"][name]["files"][channel]
    url = info["url"]
    if not url.startswith("https://dl.polyhaven.org/file/ph-assets/"):
        raise ValueError(url)
    path = cache / Path(urllib.parse.urlparse(url).path).name
    if not path.exists():
        request = urllib.request.Request(url, headers={"User-Agent": "negrWinter/Morozov asset bake"})
        with urllib.request.urlopen(request, timeout=90) as response:
            data = response.read(50 * 1024 * 1024)
        if hashlib.sha256(data).hexdigest() != info["sha256"]:
            raise ValueError("Incorrect download: " + url)
        path.write_bytes(data)
    if hashlib.sha256(path.read_bytes()).hexdigest() != info["sha256"]:
        raise ValueError("Incorrect source: " + str(path))
    return path


def cell(path, channel, size):
    # Never run scalar, AO or +Y normals through an sRGB transfer function.
    # Shift by the gutter before repeating, so the two opposite margins are
    # identical after each power-of-two reduction up through the 32 px mip.
    border = size // 32
    core = size - 2 * border
    args = ["magick", str(path), "-strip", "-filter", "Lanczos"]
    if channel == "panorama":
        args += ["-resize", f"{size}x{size//2}!"]
    else:
        if channel == "diffuse":
            args += ["-colorspace", "RGB"]
        args += ["-resize", f"{core}x{core}!"]
        if channel == "diffuse":
            args += ["-colorspace", "sRGB"]
        args += ["-roll", f"+{border}+{border}", "-write", "mpr:cell", "+delete",
                 "-size", f"{size}x{size}", "tile:mpr:cell"]
    quality = {"diffuse": "92", "nor_gl": "94", "arm": "92", "panorama": "91"}[channel]
    args += ["-sampling-factor", "4:4:4", "-quality", quality, "jpg:-"]
    return subprocess.check_output(args)


def sheet(name, width, height, layers, description):
    """One independently positionable layer per source, with physical scale in SOURCES.json."""
    svg = [f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
           f'width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
           f'  <title>Morozov · {name}</title>', f'  <desc>{description}</desc>']
    for label, x, y, w, h, data in layers:
        payload = base64.b64encode(data).decode("ascii")
        svg += [f'  <image id="{label}" x="{x}" y="{y}" width="{w}" height="{h}"',
                f'         xlink:href="data:image/jpeg;base64,{payload}"/>']
    svg += ["</svg>", ""]
    path = DEST / (name + ".svg")
    path.write_text("\n".join(svg), encoding="utf-8")
    print(path.name, width, height, path.stat().st_size, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", required=True, type=Path)
    parser.add_argument("--pack", choices=SOURCES["layout"])
    args = parser.parse_args()
    cache = args.cache.resolve()
    cache.mkdir(parents=True, exist_ok=True)
    for pack, names in SOURCES["layout"].items():
        if args.pack and args.pack != pack:
            continue
        if pack == "reflection":
            # Two complete latitude/longitude photos. Horizontal repeat and vertical clamp
            # within each half are handled separately by the glazing shader.
            layers = [(name, 0, i*512, 1024, 512,
                       cell(source(cache, name, "panorama"), "panorama", 1024))
                      for i, name in enumerate(names)]
            sheet("reflection", 1024, 1024, layers,
                  "Cloudy courtyard above, winter evening below. Poly Haven CC0, see SOURCES.json.")
            continue
        for channel in ("diffuse", "nor_gl", "arm"):
            size = 512 if channel == "arm" else 1024
            layers = []
            for i, name in enumerate(names):
                data = cell(source(cache, name, channel), channel, size)
                layers.append((name, i%2*size, i//2*size, size, size, data))
            sheet(pack+"_"+channel, size*2, size*2, layers,
                  "Poly Haven CC0. Each square has a 1/32 wrap margin on all sides. See SOURCES.json.")


if __name__ == "__main__":
    main()
