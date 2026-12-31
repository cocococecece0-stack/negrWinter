"""Discard unused atlas islands. All colour comes from the verified MakeHuman
kit. No synthetic skin, random detail or placeholder normal maps."""
from io import BytesIO
import hashlib
import json
import sys
from zipfile import ZipFile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
from surface import Doc, R, H, S, digest
import numpy as np

FILES = {'north12': 'young_caucasian_female', 'gallery': 'young_african_female',
         'archive': 'young_caucasian_female2'}


def build(source):
    pack = json.loads((R/'assets/human_v3/provenance.json').read_text())['packs'][0]
    if digest(source) != pack['sha256']:
        raise ValueError("Unexpected MakeHuman archive")
    out = H/'skin6'
    out.mkdir(exist_ok=True)
    records = {}
    with ZipFile(source) as archive:
        for key, pattern in FILES.items():
            mat = f'skins/{pattern}/{pattern}.mhmat'
            info = archive.read(mat).decode()
            assert 'explicitly released as CC0' in info
            tex = 'skins/'+pattern+'/'+next(i.split()[1] for i in info.splitlines() if i.startswith('diffuseTexture '))
            source_bytes = archive.read(tex)
            picture = Image.open(BytesIO(source_bytes)).convert('RGB').resize((1024,1024), Image.Resampling.LANCZOS)
            mask = Image.new('L', picture.size, 0)
            raster = ImageDraw.Draw(mask)
            for tier in ('mobile','pc'):
                _,a,t = next(Doc(S/'citizens'/tier/(key+'.glb')).pieces())
                uv = a['TEXCOORD_0'].copy()
                skin = np.all(uv[t,0]//2 == 1,axis=1)
                uv[:,0] = (uv[:,0]-2.05)/.9
                for tri in (uv[t[skin]]*1024).astype(int):
                    raster.polygon(tri.ravel().tolist(), fill=255)
            clean = Image.new('RGB',picture.size,(126,88,73))
            clean.paste(picture,mask=mask.filter(ImageFilter.MaxFilter(19)))
            target = out/(key+'.jpg')
            clean.save(target,quality=96,subsampling=0,optimize=True)
            records[key] = dict(member=tex, material=mat, source_sha256=hashlib.sha256(source_bytes).hexdigest(),
                                material_sha256=hashlib.sha256(archive.read(mat)).hexdigest(), derived_sha256=digest(target))
    (out/'sources.json').write_text(json.dumps(dict(pack=pack,license='CC0-1.0',textures=records),indent=2)+'\n')


if __name__=='__main__':
    build(Path(sys.argv[1]))
