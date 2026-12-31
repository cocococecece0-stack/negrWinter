"""Bake the original periodic cloud-height field, not a render or a reference photo.
Run offline only: python3 tools/rendering_v4/bake_cloud_relief.py (numpy/scipy/Pillow).
RGB = upper envelope + signed slopes. The renderer reads it as linear data.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image

N, SEED = 384, 4371
rng = np.random.default_rng(SEED)
y, x = np.indices((N, N), dtype=np.float32)
def centered(v):
    return (v + N / 2) % N - N / 2
def noise(scale):
    v = gaussian_filter(rng.normal(size=(N,N)), scale, mode="wrap")
    return (v-v.mean())/v.std()
# Curl the boundaries of the lobes; don't light rows of identical spheres.
wx=x+6*noise(13)+1.7*noise(4)
wy=y+6*noise(14)+1.7*noise(4.5)
def domes(count, radius, sharpness):
    # Periodic smooth upper envelope; avoids seams and hard Voronoi borders.
    v=np.zeros_like(x)
    for i in range(count):
        sx,sy=rng.uniform(0,N,2)
        rx,ry=rng.uniform(.66,1.38,2)*radius
        a=rng.uniform(0,np.pi)
        dx,dy=centered(wx-sx),centered(wy-sy)
        u=(dx*np.cos(a)+dy*np.sin(a))/rx
        w=(dy*np.cos(a)-dx*np.sin(a))/ry
        v+=np.exp(-sharpness*(u*u+w*w))*rng.uniform(.6,1.5)**sharpness
    return v**(1/sharpness)
broad=domes(34,42,4)
small=domes(285,17,3)
mid=domes(99,27,4)
h=.50*broad+.255*mid+.15*small+.044*noise(15)+.017*noise(3.4)
h=(h-h.min())/(h.max()-h.min())
# Signed gradients in texels, not normalized normals; the shader combines two
# rotated scales and applies the chain rule before directional lighting.
gx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*.5
gy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*.5
rgb=np.stack((h,.5+7*gx,.5+7*gy),axis=2).clip(0,1)
path=Path(__file__).resolve().parents[2]/"native/rendering/wave4/clouds/relief.png"
Image.fromarray(np.rint(rgb*255).astype('uint8')).save(path,optimize=True)
