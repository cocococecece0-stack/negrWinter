"""Mip-filtered 512 trim for gloves, straps, knit borders and winter hats."""
import hashlib
import json
from pathlib import Path
from PIL import Image

root=Path(__file__).resolve().parents[2]/'assets'
out=root/'human_v3/maps'
data={}
for suffix,src in [('', 'denim_fabric_diff_1k.jpg'),('_gl','denim_fabric_nor_gl_1k.jpg'),
                   ('_orm','living/denim_arm.jpg')]:
    p=root/src
    data['assets/'+src]=hashlib.sha256(p.read_bytes()).hexdigest()
    Image.open(p).convert('RGB').resize((512,512),Image.Resampling.LANCZOS).save(
        out/('trim'+suffix+'.jpg'),quality=95,subsampling=0)
spec=dict(author='Rob Tuytel',url='https://polyhaven.com/a/denim_fabric',
          license='https://polyhaven.com/license',version='PR85 8649ecf, 1K',sha256=data)
(out.parent/'trim.json').write_text(json.dumps(spec,indent=2)+'\n')
