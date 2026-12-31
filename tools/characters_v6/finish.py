"""Attach Blender's fitted surfaces to the existing clothing skin in-place."""
import json
import numpy as np
from surface import smooth

TEXTILES = {
    'Fold':'674146', 'Wrap':'36303b', 'Utility':'303f45',
    'Binding6':'32393a', 'Field':'474b40','Oilskin':'304951','Braid':'46323b',
}


def decorate(d,work,name,tier):
    path=work/(name+'-'+tier+'.json')
    if tier=='far' or name not in ('frost','harbor','monsoon','vesper','aviator',
                                     'north12','gallery','archive','dispatch'):
        return
    nodes=[n for n in d.g['nodes'] if n['name'] in ('Tailoring','Workwear')]
    assert len(nodes)==1, name
    primitives=d.g['meshes'][nodes[0]['mesh']]['primitives']
    order=[d.g['nodes'][j]['name'] for j in d.g['skins'][0]['joints']]
    for mat,(p,n,uv,t) in json.loads(path.read_text()).items():
        p=np.array(p)
        ids=np.zeros((len(p),4),int)
        ids[:,0]=order.index('chest')
        ids[:,1]=order.index('hips')
        w=np.zeros((len(p),4))
        w[:,0]=smooth(.916,1.057,p[:,1])
        w[:,1]=1.-w[:,0]
        attr=dict(POSITION=p,NORMAL=n,TEXCOORD_0=uv,JOINTS_0=ids,WEIGHTS_0=w)
        index=d.mat(mat,TEXTILES[mat],.87)
        d.g['materials'][index]['doubleSided']=True
        primitives.append(d.prim(attr,np.array(t),index))
