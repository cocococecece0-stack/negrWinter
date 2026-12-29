"""Condition existing CC0 scan triplets in linear space. No generated texture.
Run from repository root with Pillow, numpy and scipy. All filters wrap at edges.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

root = Path('assets')
out = root/'pbr_refinement'


def read(path):
    return np.asarray(Image.open(root/path),np.float32)/255


def load(prefix):
    return (read(f'{prefix}_{part}_1k.jpg') for part in ['diff','nor_gl','arm'])


def linear(c):
    return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)


def srgb(c):
    c = np.clip(c,.004,.87)
    return np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055)


def grain(c,radius):
    # Preserve average energy. Extract photographed pores, not a sharpened silhouette.
    l = linear(c) @ np.array([.2126,.7152,.0722],np.float32)
    return np.clip((l+.015)/(gaussian_filter(l,radius,mode='wrap')+.015)-1,-.53,.66)


def normal(n, scale):
    slopes = n*2.-1.
    slopes[:,:,:2] *= np.asarray(scale)[...,None]
    return .5+.5*slopes/np.maximum(np.linalg.norm(slopes,axis=2,keepdims=True),.001)


def write(stem,c,n,arm):
    for tag,a in [('diff_1k.jpg',c),('nor_gl_1k.jpg',n),
                  ('armh.png' if arm.shape[-1]==4 else 'arm_1k.jpg',arm)]:
        # Preserve drainage masks. Noctis also uses wall ARM for ground
        # water. Keep both this and the avenue film inputs byte-identical.
        if tag=='arm_1k.jpg' and stem in ('ashlar','aggregate','flags'):
            continue
        path = out/(stem+'_'+tag)
        Image.fromarray(np.round(np.clip(a,0,1)*255).astype('uint8')).save(path,quality=97,subsampling=0)
        print(path.name,np.round(a.mean(axis=(0,1)),3))


def quay():
    # Median groove ≈32 px (70 mm) in a 256 px course. Centre the scanned
    # cross-joints at the shader's row boundaries. Each 560 mm bed is retained.
    # The 3x sampling rate through a recess includes the broken shoulder.
    def profile(offset):
        dst = np.arange(1024,dtype=np.float32)
        span = (dst+128)%256-128
        src = dst + offset + np.sign(span)*np.interp(abs(span),
            [0,5,10,32,128],[0,10,13,11,0])
        return src
    coords = np.stack(np.meshgrid(profile(-6),profile(3),indexing='ij'))
    def remap(a):
        return np.dstack([map_coordinates(channel,coords,order=1,mode='grid-wrap')
                         for channel in np.moveaxis(a,-1,0)])
    colour = read('two_city_v5/quay_diff_1k.jpg')
    n = read('two_city_v5/quay_nor_gl_1k.jpg')
    arm = read('two_city_v5/quay_armh.png')
    # Prefilter only the compressed groove. Keep open stone at full resolution.
    def sample(a):
        groove = np.clip((.699-arm[:,:,3])*24.,0,1)[:,:,None]
        aa = gaussian_filter(a,(.88,.88,0),mode='wrap')
        return remap(a+(aa-a)*groove)
    c = sample(colour)
    h = sample(arm)
    grit = np.clip((.692-h[:,:,3])*26,0,1)
    c = linear(c)*(1.+.27*grain(c,4.6))[:,:,None]
    c *= 1.+.24*grit[:,:,None]
    # Retain source AO and height registration including chips and puddle mask.
    h[:,:,0] += .25*grit*(1.-h[:,:,0])
    write('quay',srgb(c),normal(sample(n),1.23-.19*grit),h)


def wall():
    # Sparse castle courses recorded with very dark occlusion (mean 0.44).
    # Recover the mineral midtones while leaving mortar physically recessed.
    c,n,arm = load('noctis/castle_wall_slates')
    ao = arm[:,:,0].copy()
    # Suppress broad baked shadows. Retain scanned grain and block colour.
    c_lin = linear(c)
    lum = c_lin.mean(axis=2)
    exposure = np.clip((.185/(.025+gaussian_filter(lum,24,mode='wrap')))**.46,.82,1.36)
    c_lin *= (exposure*(1.09+.22*(1.-ao))*(1.+.14*grain(c,3.1)))[:,:,None]
    write('ashlar',srgb(c_lin),normal(n,.97+.22*ao),arm)


def avenue():
    # Binder to aggregate separation from the actual 2 m road sample.
    c,n,arm = load('aurelia_art/asphalt_05')
    coarse = grain(c,12.)
    fine = grain(c,2.4)
    exposed = np.clip((arm[:,:,0]-.54)*2,0,1)
    gain = np.clip(1.22+.46*coarse+.16*fine+.16*(exposed-.5),.78,1.74)
    rgb = linear(c)
    rgb = .47*rgb+.53*rgb.mean(axis=2,keepdims=True)
    # Keep the exact source ORM for water film and road wear calculations.
    write('aggregate',srgb(rgb*gain[:,:,None]),normal(n,1.12+.09*exposed),arm)
    # 450 mm pavement squares. Preserve profile at the joints but expose grain on the face.
    c,n,arm = load('aurelia_art/concrete_pavement_02')
    pores = grain(c,6.)
    c_lin = linear(c)*(1.01+.34*pores)[:,:,None]
    write('flags',srgb(c_lin),normal(n,1.26),arm)


if __name__=='__main__':
    quay()
    wall()
    avenue()
