"""Bake the CC0 exterior arrays. Run at the repository root with Pillow, numpy
and a writable cache outside the project. No network at runtime or import.
"""
from hashlib import sha256
from io import BytesIO
from pathlib import Path
from urllib.request import urlopen
from zipfile import ZipFile
import argparse
import json

import numpy as np
from PIL import Image

OUT = Path("assets/xinhai_facades")
CATALOGUE = Path(__file__).with_name("sources.json")


def source(cache, file):
    path = cache / file["name"]
    if not path.exists():
        with urlopen(file["url"], timeout=90) as response:
            path.write_bytes(response.read())
    if sha256(path.read_bytes()).hexdigest() != file["sha256"]:
        raise ValueError(f"Unexpected source data in {path}")
    return path


def load(cache):
    inputs = json.loads(CATALOGUE.read_text())
    for entry in inputs:
        files = [source(cache, f) for f in entry["files"]]
        name = entry["id"]
        if entry["provider"] == "Poly Haven":
            albedo, normal, arm = [Image.open(path).convert("RGB") for path in files]
            yield albedo, normal, arm.getchannel(1), arm.getchannel(0)
        else:
            with ZipFile(files[0]) as z:
                def image(suffix):
                    data = z.read(f"{name}_2K-JPG_{suffix}.jpg")
                    return np.array(Image.open(BytesIO(data)), dtype=np.float32) / 255
                if name == "Metal050A":
                    metal = image("Color"), image("NormalGL"), image("Roughness")
                elif name == "SurfaceImperfections011":
                    water = image("Opacity")
                    marks = image("NormalGL")
    # Two related but distinct surfaces. The aluminium substrate comes
    # polished. Etching, water spots and oxidation soften its response.
    def plate(data):
        return Image.fromarray(np.clip(data * 255 + .5, 0, 255).astype("uint8"))

    rgb, n, r = metal
    yield (plate(rgb * (.91 - .16 * water[:, :, None])), plate(n + .12 * (marks - .5)),
           plate(r * 1.2 + .21 + .2 * water), plate(1 - .11 * water))
    # Reflectance and transmission are evaluated in the facade shader. Store
    # the mineral deposit plate, not a picture of a reflection or a room.
    yield (plate(np.repeat(water[:, :, None], 3, axis=2)), plate(marks),
           plate(.088 + .28 * water), plate(1 - .09 * water))


def pack(cache, size, suffix):
    colour = Image.new("RGBA", (size*4, size*2))
    surface = Image.new("RGB", colour.size)
    count = 0
    for i, (rgb, n, rough, ao) in enumerate(load(cache)):
        offset = (i % 4 * size, i // 4 * size)
        if not all(im.size == (2048, 2048) for im in [rgb, n, rough, ao]):
            raise ValueError("Expected native 2048 square plates")
        # Independent linear mask filtering. No normal-map swizzle in Godot.
        def resize(im):
            return im.resize((size, size), Image.Resampling.LANCZOS) if size != 2048 else im
        tile = resize(rgb)
        tile.putalpha(resize(ao))
        colour.paste(tile, offset)
        surface.paste(resize(Image.merge("RGB", (n.getchannel(0), n.getchannel(1), rough))), offset)
        count += 1
    assert count == 8
    # WebP retains AO in lossless alpha. Keep 4:4:4 for tangent vectors.
    colour.save(OUT / f"colour_{suffix}.webp", quality=95, method=4)
    surface.save(OUT / f"surface_{suffix}.jpg", quality=96, subsampling=0)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    args = parser.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    pack(args.cache, 1024, "mobile")
    pack(args.cache, 2048, "pc")
