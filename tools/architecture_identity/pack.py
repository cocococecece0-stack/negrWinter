"""Repack the tracked Poly Haven CC0 photographs. No network or generated noise."""
import base64
import io
from pathlib import Path
import xml.etree.ElementTree as ET
from PIL import Image

assets = Path(__file__).resolve().parents[2] / 'assets'
out = assets / 'architecture_identity'
out.mkdir(exist_ok=True)
for channel in ('diff', 'nor_gl', 'arm'):
    sheet = Image.new('RGB', (1024, 1024))
    for slot, (plate, key) in enumerate([('masonry', 'concrete_slab_wall_02'),
                                         ('masonry', 'brick_wall_006'),
                                         ('joinery', 'rusty_metal_sheet')]):
        src = 'diffuse' if channel == 'diff' else channel
        entry = ET.parse(assets / f'morozov/facades/{plate}_{src}.svg').find(f".//*[@id='{key}']")
        uri = entry.get('{http://www.w3.org/1999/xlink}href')
        tile = Image.open(io.BytesIO(base64.b64decode(uri.split(',')[1]))).convert('RGB')
        sheet.paste(tile.resize((512, 512), Image.Resampling.LANCZOS), (slot % 2 * 512, slot // 2 * 512))
    tile = Image.open(assets / f'detail/white_sandstone_bricks_{channel}_2k.jpg').convert('RGB')
    tile = tile.resize((480, 480), Image.Resampling.LANCZOS)
    wrap = Image.new('RGB', (512, 512))
    for x in [-464, 16, 496]:
        for y in [-464, 16, 496]:
            wrap.paste(tile, (x, y))
    sheet.paste(wrap, (512, 512))
    sheet.save(out / f'orders_{channel}.jpg', quality=95, subsampling=0, optimize=True)
