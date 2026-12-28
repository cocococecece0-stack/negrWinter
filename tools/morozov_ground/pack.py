"""Pack verified 1K CC0 scans with headless Blender, never at game startup.

Run with -- /path/to/scans /path/to/output [--download]. Sources live in
<scans>/<Poly Haven id>/<filename>. Download is optional and explicit.
"""
import hashlib
import json
from pathlib import Path
import struct
import sys
import urllib.request
import zlib

import bpy
import numpy as np

args = sys.argv[sys.argv.index('--')+1:]
cache, out = map(Path, args[:2])
out.mkdir(parents=True, exist_ok=True)
files = json.loads(Path(__file__).with_name('sources.json').read_text())
tiles = ('asphalt_snow', 'concrete_pavers', 'cracked_concrete', 'snow_01')
extent, pad = 768, 16
inner = extent - 2*pad


def decode(tile, channel):
    name = f'{tile}_{channel}_1k.jpg'
    path = cache / tile / name
    if not path.exists() and '--download' in args:
        path.parent.mkdir(exist_ok=True, parents=True)
        url = f'https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/{tile}/{name}'
        with urllib.request.urlopen(url, timeout=45) as response:
            path.write_bytes(response.read())
    assert hashlib.sha256(path.read_bytes()).hexdigest() == files[tile][name], name
    image = bpy.data.images.load(str(path.resolve()), check_existing=False)
    # Keep sRGB bytes for colour and linear bytes for data in the same RGBA.
    image.colorspace_settings.name = 'Non-Color'
    assert tuple(image.size) == (1024, 1024)
    image.scale(inner, inner)
    pixels = np.empty(inner*inner*4, np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(inner, inner, 4)[::-1]


def chunk(kind, data):
    return struct.pack('>I', len(data))+kind+data+struct.pack('>I', zlib.crc32(kind+data))


def write(name, array):
    # Independent alpha is linear height or roughness, not opacity.
    header = struct.pack('>2I5B', extent*2, extent*2, 8, 6, 0, 0, 0)
    data = b''.join(b'\x00'+row.tobytes() for row in array)
    (out / name).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR', header)+
                              chunk(b'IDAT', zlib.compress(data, 8))+chunk(b'IEND', b''))


plates = np.zeros((2, extent*2, extent*2, 4), dtype=np.uint8)
for index, tile in enumerate(tiles):
    colour, normal, arm, height = [decode(tile, k) for k in ('diff', 'nor_gl', 'arm', 'disp')]
    colour[:, :, 3] = height[:, :, 0]
    normal[:, :, 2:] = arm[:, :, :2]
    x, y = index % 2*extent, index // 2*extent
    for p, values in enumerate((colour, normal)):
        wrapped = np.pad(values, ((pad, pad), (pad, pad), (0, 0)), mode='wrap')
        plates[p, y:y+extent, x:x+extent] = np.rint(wrapped.clip(0, 1)*255).astype(np.uint8)
    print(tile, 'mean albedo+H', colour.mean((0, 1)), 'mean XYAR', normal.mean((0, 1)))
write('ground_ch.png', plates[0])
write('ground_xyar.png', plates[1])
print('GROUND_ATLASES_OK', bpy.app.version_string)
