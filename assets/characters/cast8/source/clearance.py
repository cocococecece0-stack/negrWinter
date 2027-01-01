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

def checks(d):
    pieces={}
    for label,a,t in d.pieces():
        if label=="Workwear" and a["POSITION"][:,1].max()<=1.406:continue
        if label not in ("Brim","PartnerLocks","PartnerScarf","Workwear"):continue
        assert (a["WEIGHTS_0"][:,0]==1.).all()
        assert label not in pieces
        bones=set(a["JOINTS_0"][:,0].tolist())
        assert len(bones)==1
        pieces[label]=((a["POSITION"].astype(float),t),bones)
    pairs=[("PartnerLocks","Brim"),("PartnerLocks","PartnerScarf"),
           ("PartnerLocks","Workwear"),("PartnerScarf","Workwear")]
    for first,second in pairs:
        if first not in pieces or second not in pieces:continue
        a,i=pieces[first]
        b,j=pieces[second]
        if second=="Brim" or first=="PartnerScarf": assert i==j
        yield first+"/"+second,len(hits(a,b))+len(hits(b,a))

def check():
    worst=0
    total=0
    with TemporaryDirectory() as td:
        for name in ['archive','north12']:
            for tier in ('mobile','pc','far'):
                key=Path('assets/skins/v4/citizens')/tier/(name+'.glb')
                old=dict(checks(load(BASE,key,Path(td))[0]))
                new=dict(checks(Doc(ROOT/key)))
                assert old.keys()==new.keys() and len(new)==(2 if tier=="far" else 4)
                for pair,h in new.items():
                    print(name,tier,pair,old[pair],"->",h)
                    worst+=h
                    total+=1
    assert not worst,worst
    print("BIND_CLEARANCE_PASS",total)

if __name__=="__main__":check()
