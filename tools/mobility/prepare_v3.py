"""Checked CARLA USD -> articulated sections. See assets/transport/road/v3/NOTICE.md."""
import sys
from pathlib import Path
from hashlib import sha256
import numpy as np
from pxr import Usd, UsdGeom
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

RAW, TMP = map(Path, sys.argv[1:])
TMP.mkdir(exist_ok=True, parents=True)
models = {'swiftlet':'nissan.micra', 'livery':'ford.crown', 'porter':'volkswagen.t2', 'vector':'audi.etron'}
for entry in (Path(__file__).resolve().parents[2]/'assets/transport/road/sources.sha256').read_text().splitlines():
    digest, path = entry.split(maxsplit=1)
    if path=='NOTICE.md' or any('/vehicle.'+model+'/' in path for model in models.values()):
        assert sha256((RAW/path).read_bytes()).hexdigest()==digest, path

# Static skin, moving frame, door card and glazing are independent. USD
# sections and welded islands are stable only for this checked revision.
sections = {
    'swiftlet': {0:'Trim',2:'Coach',3:'Panes',4:'Trim',5:'RimL',6:'RimR'},
    'livery': {1:'Coach',2:'Trim',3:'RimL',4:'RimR',7:'Panes',8:'Panes',
               11:'Beam',12:'Tail',13:'Beam',14:'Trim',15:'Coach',16:'Panes',
               20:'LeafR',21:'InnerR',23:'LightR',26:'Coach',27:'Trim',28:'Panes',
               32:'LeafL',33:'InnerL',35:'LightL'},
    'porter': {0:'Panes',1:'Panes',2:'Trim',3:'Trim',4:'Trim',5:'Trim',6:'Coach',
               7:'Trim',9:'Trim',11:'Trim',12:'Trim',15:'Panes',16:'RimL',17:'RimL',
               18:'RimR',19:'RimR',24:'Beam',25:'Tail',26:'Beam'},
    'vector': {0:'Trim',1:'Coach',4:'RimL',5:'RimR',8:'Beam',9:'Tail',10:'Beam',11:'Panes'}
}
groups = {
    'swiftlet': {
        0:{'':[4,10], 'Tail':[1,2], 'Beam':[5,6,7,8]},
        2:{'LeafL':[6,8], 'LeafR':[5,7]},
        3:{'LightL':[3], 'LightR':[4]},
        4:{'Steer':[10],'InnerL':[12],'InnerR':[11],'':[13,14]}},
    'livery': {2:{'Steer':[45,47,49],'':[117]}},
    'porter': {2:{'InnerL':[1],'InnerR':[0]},9:{'Steer':[7]},11:{'':[2]},
               15:{'LightL':[6],'LightR':[5]}},
    'vector': {0:{'Steer':[26], 'InnerL':[17,19,23,25], 'InnerR':[16,18,22,24],
                  '':[27,28,50]},
               1:{'LeafL':[11,13,15,17,19],'LeafR':[10,12,14,16,18]},
               11:{'LightL':[9],'LightR':[8]}}
}

def islands(c,f):
    _, remap=np.unique(c.round(4),return_inverse=True,axis=0)
    ids=remap.reshape(-1)[f]
    graph=coo_matrix((np.ones(ids.size),(ids.flatten(),np.roll(ids,1,axis=1).flatten())),shape=(len(_),len(_)))
    return connected_components(graph,directed=False)[1][ids[:,0]]

def prepare(key, src):
    src = 'vehicle.'+src
    stage = Usd.Stage.Open(str(RAW/'vehicles'/src/(src+'.usda')))
    assert UsdGeom.GetStageMetersPerUnit(stage)==1
    cache = UsdGeom.XformCache()
    records = []
    for i,node in enumerate(n for n in stage.Traverse() if n.IsA(UsdGeom.Mesh) and UsdGeom.Mesh(n).GetPointsAttr().Get()):
        if i not in sections[key]: continue
        mesh = UsdGeom.Mesh(node)
        transform = np.asarray(cache.GetLocalToWorldTransform(node))
        c = np.asarray(mesh.GetPointsAttr().Get())@transform[:3,:3]+transform[3,:3]
        assert set(mesh.GetFaceVertexCountsAttr().Get())=={3}
        f = np.asarray(mesh.GetFaceVertexIndicesAttr().Get()).reshape(-1,3)
        st = UsdGeom.PrimvarsAPI(node).GetPrimvar('st')
        uv = np.asarray(st.ComputeFlattened())
        uv = (uv.reshape(-1,3,2) if st.GetInterpolation()=='faceVarying' else uv[f]).copy()
        ids = islands(c,f)
        labels = np.full(len(f),sections[key][i],dtype='<U12')
        for label,which in groups[key].get(i,{}).items():
            labels[np.isin(ids,which)] = label
        if key=='porter':
            # No maps shipped for this donor. Use the fittings atlas and
            # physical planar projections on each triangle, including seats.
            kind = np.full(len(f),{3:1,5:1,17:1,19:1}.get(i,2))
            if i==9: kind[np.isin(ids,[3,4,5,6])] = 7
            if i==3:
                labels[c[f,1].mean(1)>0]='InnerL'
                labels[c[f,1].mean(1)<0]='InnerR'
            u = c[f]
            axis = np.abs(np.cross(u[:,1]-u[:,0],u[:,2]-u[:,0])).argmax(1)
            for a in range(3):
                uv[axis==a] = u[axis==a][:,:,[j for j in range(3) if j!=a]]
        else:
            kind = np.full(len(f),-1)
            tile = {'swiftlet':int(i==4),'livery':4,'vector':6+int(i in [4,5])}[key]
            uv = (uv.clip(.008,.992)+[tile%4,1-tile//4])*[.25,.5]
        for label in sorted(set(labels)-{''}):
            for code in np.unique(kind[labels==label]):
                use = (labels==label)&(kind==code)
                records.append((label,c,f[use],uv[use],code))
    def bounds(label):
        pts=np.concatenate([c[f.ravel()] for name,c,f,_,_ in records if name==label])
        return pts.min(0),pts.max(0)
    def centre(label): return np.mean(bounds(label),axis=0)
    lift = .007-bounds('RimL')[0][2]
    data = {}
    for j,(label,c,f,uv,kind) in enumerate(records):
        p = c.copy()
        if label.startswith('Rim') or label=='Steer':
            p -= centre(label)
        else:
            p[:,2] += lift
        index = str(j)
        data[index] = [label,kind]
        data['p'+index] = p[:,[1,0,2]]*[-1,1,1]
        data['f'+index] = f
        data['u'+index] = uv
    print(key, 'lift', round(lift,4), 'column', (centre('Steer')[[1,2,0]]*[-1,1,-1]+[0,lift,0]).round(4),
          'hub',centre('RimL').round(4), 'radius', round(centre('RimL')[2]+lift-.007,4))
    np.savez(TMP/(key+'.npz'),**data)

for key, src in models.items():
    prepare(key,src)
