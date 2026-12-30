"""python prepare.py RAW SCRATCH OUT. Requires usd-core 26.11, scipy, numpy and Pillow.
RAW contains only the files listed in sources.sha256 under the dataset paths.
Do not include collision payloads. Gameplay uses its own swept envelopes.
"""
from pathlib import Path
from hashlib import sha256
import sys
import json
import numpy as np
from pxr import Usd, UsdGeom
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

raw,tmp,out=map(Path,sys.argv[1:])
tmp.mkdir(exist_ok=True)
manifest=out/'sources.sha256'
for line in manifest.read_text().splitlines():
    digest,path=line.split(maxsplit=1)
    assert sha256((raw/path).read_bytes()).hexdigest()==digest,path

models='lincoln.mkz_2020 mercedes.sprinter mini.cooper_s_2021 audi.a2 bmw.grandtourer citroen.c3 ford.crown nissan.patrol volkswagen.t2 toyota.prius nissan.micra tesla.model3 carlamotors.carlacola mitsubishi.fusorosa audi.etron'.split()
keys='saloon courier country city tourer hatch taxi patrol shuttle hybrid compact electric freight coach quattro'.split()
parts=[
    {1:'Coach',2:'Trim',3:'RimL',4:'RimR',7:'Beam',8:'Tail',9:'Beam',10:'Trim',11:'Coach',14:'Panes',16:'Trim',17:'Coach',18:'Panes',22:'InnerL',23:'LeafL',24:'LightL',28:'InnerR',29:'LeafR',30:'LightR',34:'Panes'},
    {0:'Coach',1:'Trim',3:'Trim',4:'RimL',5:'RimR',8:'Beam',9:'Tail',10:'Beam',11:'LeafR',12:'InnerR',13:'InnerR',15:'LightR',18:'LeafL',19:'InnerL',20:'InnerL',23:'LightL',30:'Panes',31:'Panes'},
    {1:'Coach',2:'RimL',4:'RimR',10:'Trim',11:'LeafL',12:'InnerL',15:'LightL',17:'InnerR',18:'LeafR',22:'LightR',23:'Beam',24:'Tail',25:'Beam',26:'Panes',27:'Panes'}]
columns=[(.558,.373,.910),(1.364,.531,1.410),(.327,.407,1.012)]
# Section-local, welded component IDs, valid only on the checked revision.
split={(0,2):([74,75,76,77,78],[5,175]),(1,1):([],[42,43,251]),(1,3):([83,84,85,86],[]),
       (2,10):([115,118,120,121,122,123,124,125],[])}
def islands(c,f):
    _, remap=np.unique(c.round(4),return_inverse=True,axis=0)
    ids=remap.reshape(-1)[f]
    graph=coo_matrix((np.ones(ids.size),(ids.flatten(),np.roll(ids,1,axis=1).flatten())),shape=(len(_),len(_)))
    return connected_components(graph,directed=False)[1][ids[:,0]]

def atlas(name,sets,cols,rows,size):
    folder=out/name
    folder.mkdir(exist_ok=True)
    for suffix,alias in (('d',''),('n','_gl'),('orm','_orm')):
        img=Image.new('RGB',(cols*size,rows*size))
        for i,prefix in enumerate(sets):
            src,=[p for p in raw.rglob('*.png') if p.name.lower().startswith((prefix+'_'+suffix).lower())]
            tile=Image.open(src).convert('RGB').resize((size,size),Image.Resampling.LANCZOS)
            img.paste(tile,(i%cols*size,i//cols*size))
        img.save(folder/('liner'+alias+'.png'))

atlas(keys[0],['M_Interior_Lincoln'],1,1,1024)
atlas(keys[1],['T_Details_Sprinter','T_Details2_Sprinter'],2,1,1024)
atlas(keys[2],['M_Interior_Mini2021','M_WheelsFixed'],2,1,1024)
atlas('street',['T_NissanMicra_Detail','T_NissanMicra_Interior','M_Tesla_details','M_tesla_wheels','T_Details_FordCrown','T_Interior_FusoRosa','T_AudiETron_Details','T_AudiETron_Wheels'],4,2,512)

def finish(k,i,m,w):
    if 'license' in m or 'logo' in m or 'glassint' in m: return -1
    if 'front_position' in m or 'low_beam' in m or 'lightfront' in m or 'lightsfront' in m or 'ligthfront' in m: return 3
    if 'back_position' in m or 'lightback' in m or 'lightsback' in m or 'ligthback' in m: return 4
    if 'bodyw' in m or 'exterior' in m or m=='carlacola': return 0
    if 'glass' in m: return 2
    if 'rubber' in m or (w and 'black' in m): return 5
    if 'aluminium' in m or 'cover' in m or m=='white': return 6
    if k==10 and i in [0,4]: return 10+int(i==4)
    if k==11: return 12+int(w)
    if k==6: return 14
    if k==13: return 15
    if k==14: return 16+int(w)
    return 6 if w else 1

for k,key in enumerate(keys):
    src='vehicle.'+models[k]
    stage=Usd.Stage.Open(str(raw/'vehicles'/src/(src+'.usda')))
    assert UsdGeom.GetStageMetersPerUnit(stage)==1
    cache=UsdGeom.XformCache()
    records=[]
    for i,node in enumerate(n for n in stage.Traverse() if n.IsA(UsdGeom.Mesh) and UsdGeom.Mesh(n).GetPointsAttr().Get()):
        mesh=UsdGeom.Mesh(node)
        name=node.GetName()
        wheel='Wheel_' in name
        mat=str(node.GetRelationship('material:binding').GetTargets()).split('/')[-1].lower()
        kind=finish(k,i,mat.split("'")[0],wheel)
        if (k<3 and i not in parts[k]) or (k>=3 and kind<0): continue
        transform=np.asarray(cache.GetLocalToWorldTransform(node))
        c=np.asarray(mesh.GetPointsAttr().Get())@transform[:3,:3]+transform[3,:3]
        assert set(mesh.GetFaceVertexCountsAttr().Get())=={3}
        f=np.asarray(mesh.GetFaceVertexIndicesAttr().Get()).reshape(-1,3)
        st=UsdGeom.PrimvarsAPI(node).GetPrimvar("st")
        uv=np.asarray(st.ComputeFlattened())
        uv=(uv.reshape(-1,3,2) if st.GetInterpolation()=='faceVarying' else uv[f]).copy()
        if k in [1,2]:
            bank=int(i not in [1,12,19]) if k==1 else int(wheel)
            uv[:,:,0]=(bank+uv[:,:,0].clip(.001,.999))*.5
        label=parts[k][i] if k<3 else ('Front' if 'Front' in name else 'Rear')+('L' if 'Left' in name else 'R') if wheel else 'Hull'
        if (k,i) in split:
            ids=islands(c,f)
            steer,omit=split[k,i]
            keep=~np.isin(ids,steer+omit)
            if steer:
                q=np.isin(ids,steer)
                records.append(('Steer',c,f[q],uv[q],kind))
            f,uv=f[keep],uv[keep]
        records.append((label,c,f,uv,kind))
    def bounds(label):
        pts=np.concatenate([c[f.ravel()] for name,c,f,uv,kind in records if name==label])
        return pts.min(0),pts.max(0)
    a,b=bounds('RimL' if k<3 else 'FrontL')
    front=(a+b)/2
    ra,rb=bounds('RimR' if k<3 else 'RearL')
    data={}
    # The source is in metres. Align the tyre patch with the runtime floor.
    for index,(label,c,f,uv,kind) in enumerate(records):
        p=c.copy()
        if label=='Steer':
            p-=columns[k]
            assert np.max(np.abs(p[f.ravel()]))<.25, key
        elif label.startswith('Rim'):
            p-=front if label=='RimL' else (ra+rb)/2
        else:
            p[:,2]+=(.007 if k<3 else 0)-a[2]
        data[str(index)]=[label,kind]
        data['p'+str(index)]=p[:,[1,0,2]]*[-1,1,1]
        data['f'+str(index)]=f
        data['u'+str(index)]=uv
    print(key,front.round(4),'rear',((ra+rb)/2).round(4),'floor',a[2].round(4),flush=True)
    np.savez(tmp/(key+'.npz'),**data)
