"""Cast 8. Proper segment/triangle crossings in bind space, in both directions.
Rigid partners of one bone keep the same clearance for every skeletal pose.
"""
from fitting import *

def hits(one,other):
    p,t=one
    v,u=other
    e=np.unique(np.sort(t[:,[[0,1],[1,2],[2,0]]].reshape(-1,2),axis=1),axis=0)
    lo,hi=v[u].min(1),v[u].max(1)
    a,b=p[e].min(1),p[e].max(1)
    result=[]
    for i in range(0,len(e),160):
        ix,j=np.nonzero(((a[i:i+160,None]<=hi)&(b[i:i+160,None]>=lo)).all(2))
        src,dst=p[e[ix+i]].transpose(1,0,2)
        o,f,g=v[u[j]].transpose(1,0,2)
        d=dst-src
        f,g,s=f-o,g-o,src-o
        dot=lambda x,y:(x*y).sum(1)
        m,n=np.cross(d,g),np.cross(s,f)
        det=dot(m,f)
        det[abs(det)<1.e-15]=np.nan
        l,r,h=dot(s,m)/det,dot(d,n)/det,dot(g,n)/det
        mask=(l>0)&(r>0)&(l+r<1)&(h>.0001)&(h<.9999)
        result.append((src+d*h[:,None])[mask])
    return np.concatenate(result)

def contact_points(d):
    out={}
    bones=set()
    for label,a,t in d.pieces():
        if label not in ('Brim','PartnerLocks'): continue
        assert (a['WEIGHTS_0'][:,0]==1).all()
        out[label]=(a['POSITION'].astype(float),t)
        bones.update(a['JOINTS_0'][:,0].tolist())
    if len(out)!=2:return None
    assert len(bones)==1
    a,b=out.values()
    return np.concatenate([hits(a,b),hits(b,a)])

def check():
    worst=0
    with TemporaryDirectory() as td:
        for name in ['archive','north12']:
            for tier in ('mobile','pc','far'):
                key=Path('assets/skins/v4/citizens')/tier/(name+'.glb')
                old=contact_points(load(BASE,key,Path(td))[0])
                new=contact_points(Doc(ROOT/key))
                if new is None:
                    print(name,tier,'no paired cards');continue
                print(name,tier,len(old),'->',len(new))
                if len(new):
                    print(np.round(np.percentile(new,[0,50,100],axis=0)*1000,1))
                    worst+=len(new)
    assert not worst,worst

if __name__=='__main__':check()
