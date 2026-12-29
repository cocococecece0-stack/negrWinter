"""Repack existing CC0 photographs, not reference images. Preserve scan borders."""
from pathlib import Path
from PIL import Image
import xml.etree.ElementTree as ET
import base64, io

root = Path(__file__).resolve().parents[2] / "assets"
out = root / "pbr_refinement"
out.mkdir(exist_ok=True)
for channel in ("diff","nor_gl","arm"):
    sheet = Image.new("RGB",(1024,1024))
    name = "diffuse" if channel=="diff" else channel
    for cell,(plate,asset) in enumerate([
            ("joinery","grey_roof_tiles"), (None,"dark_wood"),
            ("cladding","brick_wall_12"),("cladding","box_profile_metal_sheet")]):
        if plate:
            doc = ET.parse(root/f"morozov/facades/{plate}_{name}.svg")
            entry = doc.find(f".//*[@id='{asset}']")
            data = entry.get("{http://www.w3.org/1999/xlink}href").split(",")[1]
            image = Image.open(io.BytesIO(base64.b64decode(data))).convert("RGB")
            tile = image.resize((512,512),Image.Resampling.LANCZOS)
        else:
            image = Image.open(root/f"streets/{asset}_{channel}_1k.jpg").convert("RGB")
            square = image.resize((480,480),Image.Resampling.LANCZOS)
            tile = Image.new("RGB",(512,512))
            for y in (-464,16,496):
                for x in (-464,16,496):
                    tile.paste(square,(x,y))
        sheet.paste(tile,(512*(cell%2),512*(cell//2)))
    sheet.save(out/f"river_{channel}.jpg",quality=96,subsampling=0,optimize=True)
