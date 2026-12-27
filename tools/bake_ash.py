"""Bake a repeating 1.8 m ash veneer plate. R luminance, GB slope in tangent space."""
from pathlib import Path
import numpy as np
from PIL import Image

rng = np.random.default_rng(4518)
y, x = np.mgrid[0:1024, 0:1024] / 1024
tau = 2*np.pi


def noise(nx, ny):
    values = rng.normal(size=(ny, nx))
    xx, yy = x*nx, y*ny
    i, j = xx.astype(int), yy.astype(int)
    u, v = xx-i, yy-j
    u, v = u*u*(3-2*u), v*v*(3-2*v)
    low = values[j, i]*(1-u)+values[j, (i+1) % nx]*u
    high = values[(j+1) % ny, i]*(1-u)+values[(j+1) % ny, (i+1) % nx]*u
    return low*(1-v)+high*v


grain = y + .008*noise(3, 5) + .0015*noise(7, 17)
knot = np.zeros_like(x)
for px, py, scale in [(.38,.32,1.), (.92,.62,.7), (.11,.84,.56), (.65,.09,.8)]:
    dx = ((x-px+.5) % 1-.5)/scale
    dy = ((y-py+.5) % 1-.5)/scale
    r = np.hypot(dx*.41, dy)
    grain -= .85*dy*np.exp(-r*r/.003)
    knot += np.exp(-r*r/.00018)*(.78+.22*np.cos(950*r))
phase = tau*(64*grain+.38*noise(4, 8))
lines = (.5+.5*np.sin(phase))**6
pores = np.maximum(0., noise(89, 427)-.4)
tone = .71 + .05*noise(4, 36) + .047*noise(22, 217) - .13*lines - .31*knot - .06*pores
dx = np.roll(tone, 1, 1)-np.roll(tone, -1, 1)
dy = np.roll(tone, -1, 0)-np.roll(tone, 1, 0)
vectors = np.dstack([tone, .5+.77*dx, .5+.77*dy])
out = Path(__file__).resolve().parents[1] / 'assets' / 'morozov' / 'ash_relief_1k.jpg'
Image.fromarray(np.clip(vectors*255,0,255).astype('uint8')).save(out, quality=86, subsampling=0)
