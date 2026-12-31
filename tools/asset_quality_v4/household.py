"""Build fully clothed, non-interactive family silhouettes from the licensed resident cuts."""
from mesh import *
from scipy.interpolate import PchipInterpolator

OUT=R/'assets/characters/household_v4'
def resized(source,tier,age):
    # Vary head, shoulder breadth and femur:tibia ratio separately. Retain UVs & weights.
    path=S/'citizens'/tier/(source+'.glb')
    d=Doc(path)
    young=age=='child'
    xs=[0,.108,.496,.918,1.372,1.508,1.64,1.84]
    ys=[0,.076,.292,.535,.870,.983,1.106,1.29] if young else [0,.096,.424,.801,1.207,1.329,1.457,1.651]
    y=PchipInterpolator(xs,ys)
    width=PchipInterpolator([0,.8,1.36,1.53,1.84],
        [.72,.69,.65,.9,.93] if young else [.9,.87,.83,.95,.98])
    def warp(p):
        x,h,z=p.T
        return np.stack((x*width(h),y(h),z*(width(h)*.78+.22)),axis=-1)
    for mesh in d.g['meshes']:
        for prim in mesh['primitives']:
            attr=prim['attributes']
            p=d.read(attr['POSITION'])
            n=d.read(attr['NORMAL'])
            x,h,z=p.T
            w=width(h)
            n[:,0]/=w
            n[:,2]/=(.78*w+.22)
            n[:,1]=(n[:,1]-(n[:,0]*x+n[:,2]*z*.78)*width.derivative()(h))/y.derivative()(h)
            attr['NORMAL']=d.put(unit(n))
            attr['POSITION']=d.put(warp(p),'POSITION')
            if 'TANGENT' in attr:
                t=d.read(attr['TANGENT'])
                t[:,:3]=unit(warp(p+t[:,:3]*.0001)-warp(p))
                attr['TANGENT']=d.put(t)
    skin=d.g['skins'][0]
    old=np.linalg.inv(d.read(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1))
    new=old.copy()
    new[:,:3,3]=warp(old[:,:3,3])
    for i,k in enumerate(skin['joints']):
        node=d.g['nodes'][k]
        parent=next((j for j,x in enumerate(skin['joints']) if k in d.g['nodes'][x].get('children',[])),None)
        local=new[i] if parent is None else np.linalg.inv(new[parent])@new[i]
        node['translation']=local[:3,3].tolist()
    skin['inverseBindMatrices']=d.put(np.linalg.inv(new).transpose(0,2,1).reshape(-1,16))
    for material in d.g['materials']:
        if material['name']=='Twill':
            material['pbrMetallicRoughness']['baseColorFactor']=color('ad6334' if young else '336a70')+[1.]
    # Compact orphaned buffer views left by the local bind rewrite.
    idx={}
    out=Doc()
    def repack(k):
        if k not in idx:
            a=d.g['accessors'][k]
            kind={5123:'JOINTS_0' if a['type']=='VEC4' else 'indices',5125:'indices'}.get(a['componentType'],'')
            idx[k]=out.put(d.read(k),kind or ('POSITION' if a.get('min') else ''))
        return idx[k]
    for mesh in d.g['meshes']:
        for prim in mesh['primitives']:
            prim['indices']=repack(prim['indices'])
            for k,v in prim['attributes'].items():prim['attributes'][k]=repack(v)
    skin['inverseBindMatrices']=repack(skin['inverseBindMatrices'])
    out.g.update({k:d.g[k] for k in ['scenes','nodes','skins','meshes','materials']})
    return out,path

def carry(tier):
    # Covered bassinet. Fixed visual socket for the parent's two-handed pose.
    d=Doc();m=Draw(d)
    n=10 if tier=='far' else 24
    linen=d.mat('Canvas','455662',.93)
    trim=d.mat('Binding','b9815b',.63)
    inner=d.mat('Wool','ccac94',.96)
    m.turn(linen,[(0,.002,.002),(.01,.128,.306),(.048,.15,.349),(.205,.176,.38),(.209,.159,.36),(.088,.132,.321)],n)
    m.turn(trim,[(.182,.175,.38),(.195,.18,.385),(.21,.176,.382),(.212,.16,.36)],n)
    m.turn(inner,[(.114,.14,.326),(.199,.16,.355),(.224,.114,.252),(.231,.002,.004)],n)
    for v in d.g['materials']:v['doubleSided']=True
    a=np.linspace(0,np.pi,n+1)
    sections=[]
    for r in np.linspace(0,1,6 if n>10 else 4):
        sections.append(np.stack([.169*np.cos(a),.196+np.sin(a)*(.188-.012*r),-.366+r*.263+.041*np.sin(a)],axis=-1))
    m.loft(linen,sections)
    for i in [0,-1]:
        for j in range(n):
            if n>10:m.rod(trim,sections[i][j],sections[i][j+1],.004,5)
    m.loft(linen,[sections[0],sections[0]*[1,0,1]+[0,.196,0]])
    for sign in [-1,1]:
        m.loft(trim,[np.column_stack([sign*(.165-.058*np.sin(a))+off,.144+.313*np.sin(a),.152*np.cos(a)]) for off in [-.011,.011]])
    m.emit('Carrier')
    return d,None

def run():
    rows={}
    for tier in ('mobile','far'):
        for age,source in [('child','relay'),('teen','garden'),('infant',None)]:
            d,path=resized(source,tier,age) if source else carry(tier)
            name=tier+'/'+age+'.glb'
            d.save(OUT/name)
            rows[name]={'source':str(path.relative_to(R)) if path else 'original household.py','source_sha256':digest(path or Path(__file__)),
                'sha256':digest(OUT/name),'triangles':sum(len(t) for _,a,t in d.pieces())}
    (OUT/'sources.json').write_text(json.dumps(rows,indent=2)+'\n')
if __name__=='__main__':run()
