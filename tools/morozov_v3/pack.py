"""Pack the 30 metre scan as linear large-scale asphalt modulation."""
from pathlib import Path
import hashlib, json, subprocess, sys
import numpy as np
from PIL import Image
src=Path(sys.argv[1])
src.mkdir(parents=True,exist_ok=True)
maps={}
for key,spec in json.loads(Path(__file__).with_name('road.json').read_text()).items():
    f=src/spec['url'].rsplit('/',1)[1]
    if not f.exists():
        subprocess.run(['curl','-fsSL','--retry','3',spec['url'],'-o',str(f)],check=True)
    assert hashlib.md5(f.read_bytes()).hexdigest()==spec['md5']
    maps[key]=np.asarray(Image.open(f).convert('RGB'),dtype=np.float32)/255
    print(key,np.percentile(maps[key],[1,25,50,75,99],axis=(0,1)),flush=True)
d=maps['Diffuse'].mean(axis=2)
height=maps['Displacement'][:,:,0]
arm=maps['arm']
n=maps['nor_gl'][:,:,:2]
r=np.dstack([n,d*(.7+.39*arm[:,:,0]),height*.85+.15*arm[:,:,1]])
Image.fromarray(np.rint(r*255).astype(np.uint8)).save('assets/morozov_v3/road.png')
