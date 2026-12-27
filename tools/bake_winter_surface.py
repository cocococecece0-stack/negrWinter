"""Offline Morozov snow plate. Original tile, no input files or runtime noise."""
from pathlib import Path
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[1] / "assets" / "morozov"
root.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(2237)
n = 1024
y, x = np.mgrid[0:n, 0:n] / n


def field(nx, ny, offset=0):
    grid = rng.standard_normal((ny, nx))
    u, v = x * nx, (y + offset) * ny
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = u - i, v - j
    a, b = a*a*(3-2*a), b*b*(3-2*b)
    lo = (1-a)*grid[j % ny, i % nx] + a*grid[j % ny, (i+1) % nx]
    hi = (1-a)*grid[(j+1) % ny, i % nx] + a*grid[(j+1) % ny, (i+1) % nx]
    return lo*(1-b) + hi*b


wind = field(5, 4)*.022 + field(9, 7)*.007
crust = np.maximum(0, field(8, 35, wind))
dune = field(8, 6)*.32 + crust*.47 + field(21, 57, wind)*.17
grain = field(135, 156)*.078 + field(305, 312)*.037
relief = dune + grain
luma = np.clip(211 + 31*dune + 122*grain, 110, 254)
dx = np.roll(relief, 1, 1) - np.roll(relief, -1, 1)
dy = np.roll(relief, -1, 0) - np.roll(relief, 1, 0)
normal = np.dstack((dx, dy, np.full_like(dx, .435)))
normal /= np.linalg.norm(normal, axis=2, keepdims=True)
for kind, pixels in [('diff', luma), ('nor_gl', (normal + 1)*127.5)]:
    Image.fromarray(pixels.astype('uint8')).save(root / f'windcrust_{kind}_1k.jpg',
                                                 quality=83, subsampling=0)
