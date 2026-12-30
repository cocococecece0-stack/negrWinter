"""Vector: conservative *continuous* test around the steering column's local Z axis.
Clip triangles by the axial interval, then measure closest projected XY radius.
"""
from fleet import *
def clip(poly,sign,limit):
    out=[]
    for a,b in zip(poly,poly[1:]+poly[:1]):
        da,db=(a[2]-limit)*sign,(b[2]-limit)*sign
        if da<=0:out.append(a)
        if (da<=0)!=(db<=0):out.append(a+(b-a)*(da/(da-db)))
    return out

def nearest(poly):
    points=np.array(poly)[:,:2]
    segments=np.roll(points,-1,axis=0)-points
    orient=points[:,0]*segments[:,1]-points[:,1]*segments[:,0]
    if orient.min()>0 or orient.max()<0:return 0.
    u=np.clip(-(points*segments).sum(1)/np.maximum((segments**2).sum(1),1e-15),0,1)
    return np.linalg.norm(points+u[:,None]*segments,axis=1).min()

def sweep(tier,changed):
    path=tier+'.glb'
    pieces=list(Doc(V/'vector'/path if changed else source('vector')/path).pieces())
    if not changed:pieces+=list(Doc(base/'road/v3/voyage'/path).pieces())
    pieces+=list(Doc(base/'road/fittings'/path).pieces())
    p=next(a['POSITION'] for k,a,_ in pieces if k=='Steer')
    radius=np.linalg.norm(p[:,:2],axis=1).max()
    grip=np.hypot(.46*np.ptp(p[:,0]),.033)
    results={}
    for label,r,low,high in [('wheel',radius,p[:,2].min(),p[:,2].max()),('knuckle',grip+.052,-.035,.069)]:
        for k,a,t in pieces:
            if k not in ['Coach','Trim','Reveal_vector','Instrument']:continue
            p0=a['POSITION']-spec('vector')['column']
            if k=='Instrument':
                mount=([.339,.108,-.109] if changed else [.308,.154,-.116])
                p0=a['POSITION']@(rot([0,1,0],-.23)@rot([1,0,0],-.14)).T+mount
            l=p0[t].min(1);h=p0[t].max(1)
            near=(l[:,2]<=high)&(h[:,2]>=low)
            near&=(l[:,:2]<=.25).all(1)&(h[:,:2]>=-.25).all(1)
            hits=0
            for triangle in p0[t[near]]:
                section=clip(clip(list(triangle),-1,low),1,high)
                if section and nearest(section)<r:hits+=1
            results[label+'/'+k]=hits
    return results

if __name__=='__main__':
    for tier in profiles[:2]:
        for changed in [False,True]:
            counts=sweep(tier,changed)
            print(tier,changed,counts)
            if changed:assert not sum(counts.values())
