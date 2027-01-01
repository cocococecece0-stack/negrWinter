"""Blender 5.3 asset build. Keep hm08's actual 2K face texels on a compact page.
Only the exposed UV islands of clothed adults enter the game. No noise source.
"""
import bpy
import hashlib
import json
import sys
import tempfile
import zipfile
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parents[1]
ASSETS = HERE.parents[1]
PACK = json.loads((ASSETS/'human_v3/provenance.json').read_text())['packs'][0]
SOURCE = Path(sys.argv[sys.argv.index('--') + 1])
NAMES = {'courier': ('young_caucasian_male',5), 'north12': ('young_caucasian_female',1),
         'gallery': ('young_african_female',4), 'dispatch': ('young_asian_female',1),
         'archive': ('young_caucasian_female2',1)}
OUT = HERE/'dermis'
OUT.mkdir(exist_ok=True)
sha = lambda b: hashlib.sha256(b).hexdigest()
assert sha(SOURCE.read_bytes()) == PACK['sha256']
ledger = {}
scene = bpy.context.scene
scene.view_settings.view_transform = 'Standard'
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGB'
scene.render.image_settings.color_depth = '8'
scene.render.dither_intensity = 0.0


def read(path):
    tex = bpy.data.images.load(str(path), check_existing=False)
    tex.colorspace_settings.name = 'Non-Color'
    raw = np.empty(tex.size[0]*tex.size[1]*4, np.float32)
    tex.pixels.foreach_get(raw)
    rgb = raw.reshape(tex.size[1],tex.size[0],4)[::-1,:,:3].copy()
    bpy.data.images.remove(tex)
    return rgb


def write(name, data, row):
    page = bpy.data.images.new(name, width=768, height=768, alpha=False, float_buffer=False)
    page.colorspace_settings.name = 'Non-Color'
    buf = np.ones((768,768,4),np.float32)
    buf[:,:,:3] = data[::-1].clip(0.,1.)
    page.pixels.foreach_set(buf.ravel())
    page.filepath_raw = str(OUT/(name+'.png'))
    page.file_format = 'PNG'
    page.save()
    bpy.data.images.remove(page)
    row[name] = sha((OUT/(name+'.png')).read_bytes())


def blur(a, repeats):
    for _ in range(repeats):
        for axis in (0,1):
            a = .5*a+.25*(np.roll(a,1,axis)+np.roll(a,-1,axis))
    return a


def remap(k, full, body):
    # Monotone piecewise atlas. The 512x512 centre is a 1:1 sample.
    u = np.interp(k,[0,240,752,768],[0,1504,2016,2048])
    v = np.interp(k,[0,128,640,768],[0,800,1312,2048])
    x,y = np.meshgrid(u,v)
    weight = np.minimum.reduce([x-1504,2016-x,y-800,1312-y])
    # The low frequency outer islands come from the already masked hand/neck page.
    coarse = blur(body,3)
    a = coarse[(y*.5).astype(int),(x*.5).astype(int)]
    b = full[y.astype(int),x.astype(int)]
    return a + (b-a)*np.clip(weight/16.,0.,1.)[:,:,None], x/2048., y/2048.


def build(kit,name,folder,slot,tmp):
    src = 'skins/'+folder+'/'
    material = src+folder+'.mhmat'
    license_text = kit.read(material).decode()
    assert 'explicitly released as CC0' in license_text
    tex = src+next(s.split()[1] for s in license_text.splitlines() if s.startswith('diffuseTexture '))
    data = kit.read(tex)
    row = ledger[name] = dict(member=tex,source=sha(data),license_member=material,
                              license_sha256=sha(kit.read(material)),outputs={})
    tmp.write_bytes(data)
    original = read(tmp)
    assert original.shape == (2048,2048,3)
    path = ASSETS/'characters/hero_v4/skin6'/(name+'.jpg')
    if not path.exists():
        path = ASSETS/'human_v3/maps'/('skin%d.jpg'%slot)
    row.update(outer=str(path.relative_to(ASSETS)),outer_sha256=sha(path.read_bytes()))
    rgb,u,v = remap(np.arange(768)+.5,original,read(path))
    # Measured hm08 UV landmarks. V runs across the face, U down the nose.
    r = abs(v-.5165)
    def patch(a,b,c,d):
        return np.exp(-((u-a)/c)**2-((r-b)/d)**2)
    cheek = patch(.866,.048,.023,.023)
    ear = patch(.86,.099,.039,.025)
    nose = patch(.865,0,.024,.014)
    mouth = patch(.903,0,.01,.023)
    lid = patch(.836,.033,.010,.018)
    beard = patch(.928,.014,.035,.046) if name=='courier' else 0
    # Residuals of the licensed source only. Remove lighting gradients before
    # deriving height and roughness, never emboss broad changes in complexion.
    lum = rgb @ np.array([.28,.57,.15])
    fine = lum-blur(lum,9)
    relief = blur(fine.clip(-.055,.055),1)
    dy,dx = np.gradient(relief)
    gain = 1.72-.66*lid+.6*beard
    # +Y in tangent space corresponds to decreasing raster Y.
    normals = np.dstack((-dx*gain,dy*gain,np.ones_like(lum)))
    normals /= np.linalg.norm(normals,axis=2,keepdims=True)
    cavity = np.clip(-fine*1.14,0,.095)
    rough = .615-.118*nose-.046*patch(.807,0,.032,.044)-.152*mouth-.062*lid+.033*cheek+.046*beard
    arm = np.dstack((1.-cavity, np.clip(rough-.82*fine,.37,.78),np.zeros_like(lum)))
    # Warm the thin skin and cool the beard. Preserve source freckles and lips.
    flush = .66*cheek+.46*ear+.31*nose
    rgb = rgb*(1.+flush[:,:,None]*[.036,-.046,-.032])
    rgb += fine.clip(-.04,.04)[:,:,None]*.22
    rgb *= 1.+np.asarray(beard)[...,None]*[-.058,-.03,-.008]
    write(name,rgb,row['outputs'])
    write(name+'_gl',.5+.5*normals,row['outputs'])
    write(name+'_orm',arm,row['outputs'])


with zipfile.ZipFile(SOURCE) as kit, tempfile.TemporaryDirectory() as tmp:
    for name,(folder,slot) in NAMES.items():
        build(kit,name,folder,slot,Path(tmp)/'hm08.png')
(HERE/'skin_sources.json').write_text(json.dumps(dict(pack=PACK,license='CC0-1.0',textures=ledger),indent=2)+'\n')
