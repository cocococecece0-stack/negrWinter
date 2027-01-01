"""Blender 5.3.1. Repack the original CC0 hair fibres without runtime samplers.
Stored RGB is straight sRGB. Resample coverage in premultiplied space. Use
the old boot quadrants exactly. Keep normal and ORM on their original UVs.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib
import json
import sys
import zipfile

import bpy
import numpy as np

OUT = Path(__file__).resolve().parents[1]
KIT = Path(sys.argv[sys.argv.index('--') + 1])
source = json.loads((OUT.parent/'cast7/skin_sources.json').read_text())['pack']
NAMES = ['short04','bob02','short01','short02','afro01','ponytail01','braid01','bob01',
         'eyebrow001','eyebrow002']
ledger = []
def sha(raw): return hashlib.sha256(raw).hexdigest()

def read(path):
    image = bpy.data.images.load(str(path),check_existing=False)
    image.colorspace_settings.name = 'Non-Color'
    image.alpha_mode = 'CHANNEL_PACKED'
    buf = np.empty(image.size[0]*image.size[1]*4,np.float32)
    image.pixels.foreach_get(buf)
    data = buf.reshape(image.size[1],image.size[0],4)[::-1].copy()
    bpy.data.images.remove(image)
    return data

def filter_area(data):
    # 2048 -> 512 exactly, including source pixels touched by fine wisps.
    rgb = data[:,:,:3]
    a = data[:,:,3:]
    rgb *= a
    out = data.reshape(512,4,512,4,4).mean(axis=(1,3))
    out[:,:,:3] /= np.maximum(out[:,:,3:],.001)
    return out

def contrast(data,weight):
    # Local strand separation from the source, without copying large
    # specular patches into the fibres. Only sharpen covered texels.
    blur = data.copy()
    for axis in (0,1):
        blur = .5*blur+.25*(np.roll(blur,-1,axis)+np.roll(blur,1,axis))
    keep = np.minimum(blur[:,:,3:],data[:,:,3:])
    data[:,:,:3] += weight*keep*(data[:,:,:3]-blur[:,:,:3])
    return data.clip(0.,1.)

assert sha(KIT.read_bytes())==source['sha256']
atlas = np.zeros((1280,2048,4),np.float32)
with zipfile.ZipFile(KIT) as kit, TemporaryDirectory() as tmp:
    for i,name in enumerate(NAMES):
        path = ('hair/' if i<8 else 'eyebrows/')+name+'/'
        mat = path+name+'.mhmat'
        text = kit.read(mat).decode()
        assert 'explicitly released as CC0' in text
        diffuse = path+next(r.split()[1] for r in text.splitlines() if r.startswith('diffuseTexture'))
        ledger.append(dict(tile=i,source=diffuse,sha256=sha(kit.read(diffuse)),
                           material=mat,license_sha256=sha(kit.read(mat))))
        png = Path(tmp)/'src.png'
        png.write_bytes(kit.read(diffuse))
        data = read(png)
        if i<8:
            data = contrast(filter_area(data),1.25)
            x,y = (i%4)*512,(i//4)*512
            atlas[y:y+512,x:x+512] = data
        else:
            # The fitted eyebrow UVs are in [0.29,0.84]. Retain the full
            # width, downfilter a vertical crop using linear interpolation.
            v = np.linspace(128.,447.,256)
            a = v.astype(int)
            w = (v-a)[:,None,None]
            x = (i-8)*512
            atlas[1024:,x:x+512] = (1.-w)*data[a]+w*data[a+1]
boots = OUT.parents[1]/'human_v3/maps/details.png'
atlas[1024:,1024:] = read(boots)[512:768]
page = bpy.data.images.new('cast8',width=2048,height=1280,alpha=True,float_buffer=False)
page.colorspace_settings.name='Non-Color'
page.alpha_mode='CHANNEL_PACKED'
page.pixels.foreach_set(np.ascontiguousarray(atlas[::-1]).ravel())
dest=OUT/'groom.png'
page.filepath_raw=str(dest)
page.file_format='PNG'
page.save()
bpy.data.images.remove(page)
restored=read(dest)
assert np.max(abs(restored-atlas))<.005
(OUT/'groom.json').write_text(json.dumps(dict(archive=source,license='CC0-1.0',sources=ledger,
    boot_tiles='assets/human_v3/maps/details.png',boot_hash=sha(boots.read_bytes()),
    output=sha(dest.read_bytes())),indent=2)+'\n')
print('GROOM_PASS',sha(dest.read_bytes()))
