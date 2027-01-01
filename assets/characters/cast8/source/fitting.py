"""Wave 8 corrective fitting in metres on the published, clothed Wave 7 cast.
One operation per skinned surface. Never bind new bones or change expressions.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import subprocess
import sys

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parents[1]
ROOT = HERE.parents[2]
sys.path.insert(0,str(ROOT/'assets/characters/cast7/source'))
from sculpt import Doc, unit, digest, smooth, joint_names, stats, compact_document, emit, LEADS
from surface import normals
from orbit import depth
from fringe import sweep
BASE = "87feb454eb4c8436d55a5eadb3011feb884ec0f0"
# Raise inner third, relax arch, narrow brow, lip corner, nasal tip, jaw
# and temple. Independent measurements for each identity in millimetres.
FACE = {
    "north12": (5.5, -1.1, .83, 1.5, -.75, 1.1, 1.45),
    "gallery": (4.45, -.7, .9, .9, 1.3, -.8, 1.65),
    "dispatch": (2.7, .1, .92, 1.2, -.34, .92, 1.4),
    "archive": (4.1, -1.25, .83, .32, -.95, .76, -1.08),
    "courier": (1.32, .5, .95, .68, -.4, 1.25, .42),
}

def soften(a, t, mask, width, strength):
    """Normal field across coincident card seams. Preserve opposed normals."""
    pos = a["POSITION"][mask]
    norm = a["NORMAL"][mask]
    ids = cKDTree(pos).query(pos, k=min(22,len(pos)))[1]
    q = norm[ids]
    w = np.exp(-np.sum((pos[:,None]-pos[ids])**2,axis=2)/width**2)
    w *= np.maximum(.0, np.sum(q*norm[:,None],axis=2))
    a["NORMAL"][mask]=unit(norm*(1-strength)+strength*unit((w[:,:,None]*q).sum(1)))

def contact(a,t,b,look):
    """Drape a brow on the actual forehead at its new arch, not the old Z."""
    lane = a["TEXCOORD_0"][:,0]//2
    tri = t[(lane[t]==1).all(1)]
    p = b["POSITION"]
    uv = b["TEXCOORD_0"]
    use = (uv[:,0]//2==2)&(uv[:,1]>.75)
    if not np.any(use):return
    x,y,z=p[use].T
    inside,arch,taper,*_ = FACE.get(look,(3.0,-.42,.89))
    r=abs(x)
    peak=np.exp(-((r-.037)/.012)**2)
    forehead = smooth(.039,.011,r)
    shelf=np.mean(y)+.002*peak
    y += (shelf-y)*(1.-taper)+.001*(inside*forehead+arch*peak+.54*np.sign(x))
    x += np.sign(x)*.0011*forehead
    # Reject the interior of the eye and skull. A little lift at the
    # inner edge leaves a soft transition from the eyebrow to the lid.
    order = np.argsort(y)
    front = np.diag(depth(a['POSITION'],tri,x[order],y[order]))[np.argsort(order)]
    ok = np.isfinite(front)&(np.abs(front-z)<.013)
    z = np.where(ok,front-.00094-.00032*forehead,z)
    p[use] = np.stack((x,y,z),axis=1)
    # Normals of these cards follow the nearest patch of forehead.
    head=(lane==1)&(a['POSITION'][:,1]>1.58)&(a['POSITION'][:,2]<-.045)
    _, idx=cKDTree(a['POSITION'][head]).query(p[use],k=4)
    b['NORMAL'][use]=unit(a['NORMAL'][head][idx].mean(1))

def planes(a,t,look):
    """Sculpt lower facial planes. Leave both the moving lid and globe fixed."""
    p=a['POSITION']
    orig=p.copy()
    lane=a['TEXCOORD_0'][:,0]//2
    x,y,z=orig.T*1000.
    r=np.abs(x)
    lip=1565. if look in ('north12','gallery','dispatch','archive','bakery','barista','market') else 1549.
    factor=(lane==1)*smooth(-69,-95,z)*smooth(1500,1517,y)*smooth(1616,1604,y)
    age={'garden':.86,'smith':1.,'relay':.48,'broker':.34,'market':.27}.get(look,0.)
    if look in FACE:
        _,_,_,rise,nose,jaw,cheek=FACE[look]
    else:
        # Slightly different planes for the secondary, older residents.
        i=list(sorted(SECONDARY)).index(look)
        rise,nose,jaw,cheek=.61-age,.31*(i%4-1.5),(-1)**i*.94,1.32-age*2.45
    def w(a,b,u,v):
        return factor*np.exp(-((r-a)/u)**2-((y-b)/v)**2)
    corner=w(22,lip+1,8.,6.)
    chin=w(13,lip-25,24,14)
    cheekbone=w(36,lip+30,25,19)
    p[:,0]+=.001*np.sign(x)*(jaw*w(35,lip-16,25,16)+.7*cheek*cheekbone)
    p[:,1]+=.001*((rise+.37*np.sign(x))*corner-.95*age*cheekbone)
    p[:,2]-=.001*(.43*jaw*chin+cheek*cheekbone+nose*w(0,lip+34,10,8)
                   -.53*w(10,lip+22,4,2.6)+.62*w(5,lip+7,6,3.1)
                   +.73*w(0,lip-5,13,3.4)-.65*w(0,lip-14,12,3)
                   -(.51+age)*w(23,lip+8,4,9)-.51*corner)
    normals(a,t,orig)
    soft=(lane==1)&(abs(x)<52)&(z<-67)&(y>lip+35)&(y<lip+99)
    if soft.any():
        soften(a,t,soft,.0024,.37 if look!='archive' else .52)
    if 'COLOR_0' in a:
        # Retain the ray-baked visibility, grade just the philtrum, alae
        # and vermilion seam, including the independent corners.
        # Reserved low half of A. The paired action in wear.gdshader
        # is a lateral lip release independent of the existing AA / Blink.
        a['COLOR_0'][:,3]=.41*corner*(1.+np.sign(x)*.12)
        a['COLOR_0'][:,0]*=1.-.14*w(9,lip+22,4,3)-.13*w(0,lip,20,1.85)-.055*corner

def hat(a,t,hood,tier):
    """Interpolate the original 8 rings. Add a turned rim and a soft crown."""
    p=a['POSITION']
    rings=p.reshape(8,-1,3).copy()
    cols=rings.shape[1]
    uv=a["TEXCOORD_0"].reshape(8,cols,2)
    k=np.arange(8,dtype=float)
    if hood:
        # Unfold the triangular peak over the temple. Bring the lower
        # lip of the opening forward over the ends of the fabric panels.
        for j in range(8):
            x,y,z=rings[j].T
            edge=abs(uv[j,:,0]*2.-1.)**4
            z-=edge*[0,.007,.026,.029,.006,-.003,-.005,0][j]
            y+=edge*[0,.001,.002,-.004,.002,.003,-.001,0][j]
            x*=1.+[0,-.026,-.037,-.026,-.017,.016,.044,.075][j]
        # The geometric pole at the top must not open when the actor nods.
        rings[-1,:,1]=1.795+.0005*np.cos(uv[-1,:,0]*np.pi)
    else:
        # The original spherical cap was centred forward of the hair.
        # Fit the complete rear volume. Round the double welt over the ears.
        for j in range(8):
            u=uv[j,:,0]*2.*np.pi
            x,y,z=rings[j].T
            x*=[1.015,1.032,1.013,1.0,1.039,1.031,1.02,1.][j]
            z+=[.008,.009,.01,.011,.014,.018,.021,.024][j]
            y+=.004*(1.+np.sin(u))*(1.-uv[j,:,1])+.003*np.sin(2*u+.12)
            x+=.008*(j/7.)**2
            z+=.004*np.cos(u*3+.37)*(j/7.)
        rings[-1,:,1]=1.786+.001*np.cos(uv[-1,:,0]*2.*np.pi)
        rings[:,-1]=rings[:,0]
    levels=k
    if tier!='far':
        levels=np.sort(np.r_[k,([1.5,2.5,3.5,4.5,5.5] if hood else [.5,1.76,1.93,2.13,2.3,4.5,5.5])])
    q=CubicSpline(k,rings,bc_type='natural')(levels)
    uvnew=np.array([np.c_[uv[0,:,0],np.full(cols,1.-j/7.)] for j in levels])
    if not hood:
        for j,row in zip(levels,q):
            bend=-.0036*np.exp(-((j-2.13)/.15)**2)+.0024*np.exp(-((j-1.93)/.12)**2)
            row[:,0]+=bend*np.cos(uv[0,:,0]*2*np.pi)
            row[:,2]-=bend*np.sin(uv[0,:,0]*2*np.pi)
    else:
        # Only two extra columns along each rolled selvedge. A folded
        # return is visible even in strict profile and deep shadow.
        if tier!='far':
            for side in (0,-1):
                row=q[:,side]
                scale=np.minimum(1.,(7.-levels)*1.65)
                delta=np.stack([scale*(.0034 if side==0 else -.0034),scale*.0004,-scale*.004],axis=1)
                mid=row+delta
                end=row+2.*delta+[0.,0.,.005]
                band=np.stack((end,mid),axis=1)
                band[-1]=row[-1]+np.array([[0.,-.00028,.00041],[.00023,-.00014,.00027]])
                if side==0:q=np.concatenate([band,q],1)
                else:q=np.concatenate([q,band[:,::-1]],1)

            l=uvnew[:,0:1].copy()
            l[:,:,0]=-.016
            m=l.copy()
            m[:,:,0]=-.008
            uvnew=np.concatenate((l,m,uvnew,m+[1.016,0],l+[1.032,0]),axis=1)
    n=q.shape[1]
    front=np.arange(n-1)+np.arange(len(levels)-1)[:,None]*n
    tri=(front.reshape(-1,1,1)+np.array([[0,1,n+1],[n+1,n,0]])).reshape(-1,3)
    # Both fabrics face out. The source hood had its outside on the back face.
    v=q.reshape(-1,3)
    fields=np.zeros_like(v)
    corners=v[tri]
    planes=np.cross(corners[:,1]-corners[:,0],corners[:,2]-corners[:,0])
    for col in tri.T: np.add.at(fields,col,unit(planes))
    if not hood:
        grid=fields.reshape(-1,n,3)
        grid[:,0]+=grid[:,-1]
        grid[:,-1]=grid[:,0]
    assert np.all(np.linalg.norm(fields,axis=1)>1.e-6)
    for key in ['JOINTS_0','WEIGHTS_0']:
        assert len(np.unique(a[key],axis=0))==1
        a[key]=np.tile(a[key][0],(len(v),1))
    # Preserve the original UV chart and all vertex indices at the
    # authored rings. Append only the newly inserted curves and return.
    first=(n-cols)//2
    rows=np.nonzero(np.isin(levels,k))[0]
    ids=(rows[:,None]*n+np.arange(first,first+cols)).ravel()
    order=np.r_[ids,np.setdiff1d(np.arange(len(v)),ids)]
    remap=np.argsort(order)
    a['POSITION']=v[order]
    a['NORMAL']=unit(fields[order])
    coords=uvnew.reshape(-1,2)[order]
    coords[:len(p)]=uv.reshape(-1,2)
    a['TEXCOORD_0']=coords
    return remap[tri]

SECONDARY=['bakery','relay','broker','barista','docks','garden','smith','market']

def tucked(a,t):
    # Taper bob roots under the cuff by varying radial distance, never
    # shorten the bob itself. The loose tails stay above the wool.
    p=a['POSITION']
    orig=p.copy()
    x,y,z=p.T
    f=smooth(1.619,1.659,y)
    dz=z+.008
    r=np.sqrt((x/.081)**2+(dz/.100)**2)
    k=np.interp(y,[1.658,1.72,1.743,1.761],[.99,.96,.80,.44])
    weight=1.+f*(np.minimum(1.,k/np.maximum(r,.001))-1.)
    x*=weight
    z[:]=dz*weight-.008-.007*smooth(.05,.085,z)*smooth(1.59,1.642,y)
    tail=smooth(1.562,1.467,y)
    x+=np.sign(x)*.005*tail
    y+=.016*tail
    normals(a,t,orig)

def collar(a,t,inner,name):
    """Cut two nested rolls on the original UV courses. No extra rings.
    Keep the bulky outside layer clear of the raised soft lining.
    """
    p=a["POSITION"]
    # Author radius,height in mm, outer hem upwards and back down the lining.
    outer=[(141,1392),(157,1412),(161,1441),(150,1450),(155,1457),
           (149,1477),(136,1485),(128,1476),(127,1410)]
    lining=[(110,1422),(116,1460),(114,1486),(102,1497),(90,1495),(87,1453)]
    course=lining if inner else outer
    ring=p.reshape(len(course),-1,3)
    n=ring.shape[1]
    assert (a["JOINTS_0"][:,0]==1).all() and (a["WEIGHTS_0"][:,0]==1).all()
    for j,(r,h) in enumerate(course):
        u=a['TEXCOORD_0'][j*n:(j+1)*n,0].astype(float)
        angle=-2*np.pi*u if inner else (u-.25)*np.pi*2
        x,z=np.cos(angle),np.sin(angle)
        # Same shoulder slope on both wraps, a higher lap on one side
        # and a shallow depression under the chin.
        fall=(10 if name=='north12' else -7)*x+14*z-7*z*z
        crease=np.sin(3.*angle+j*.27+1.2)
        rad=r+crease*1.8
        if name=='archive': h-=7
        ring[j,:,0]=x*rad*.001
        ring[j,:,2]=(z*(rad+6.)-13.)*.001
        ring[j,:,1]=(h+fall+3.*crease)*.001
        ring[j,-1]=ring[j,0]
    # Turn both layers outwards. Do not let their UV seams break normals.
    face=p[t]
    flat=np.cross(face[:,1]-face[:,0],face[:,2]-face[:,0])
    radial=face.mean(1)
    radial[:,1]=0.
    if (flat*radial).sum()<0.:
        t=t[:,[0,2,1]]
        flat=-flat
    summed=np.zeros_like(p)
    for index in t.T: np.add.at(summed,index,unit(flat))
    rows=summed.reshape(-1,n,3)
    rows[:,0]+=rows[:,-1]
    rows[:,-1]=rows[:,0]
    a['NORMAL']=unit(summed)
    return t

def under_wrap(a,t,name):
    """Curve the hair ends towards the nape inside the neck opening."""
    p=a["POSITION"]
    orig=p.copy()
    x,y,z=p.T
    low=smooth(1.6,1.522,y)
    r=np.sqrt(x*x+(z+.013)**2)
    limit=.076 if name=='north12' else .072
    factor=1.-low*(1.-np.minimum(1.,limit/np.maximum(.001,r)))
    x*=factor
    z[:]=(z+.013)*factor-.013
    if name=='north12': y+=low*.017
    normals(a,t,orig)


def make(d,name,tier,hero):
    for node in d.g['nodes']:
        if 'mesh' not in node: continue
        label=node['name']
        for prim in d.g['meshes'][node['mesh']]['primitives']:
            a={k:d.read(i) for k,i in prim['attributes'].items()}
            t=d.read(prim['indices']).astype(int).reshape(-1,3)
            lane=a['TEXCOORD_0'][:,0]//2
            if label in ['North12','Portrait','Resident'] and (lane==1).any():
                planes(a,t,name)
                if tier!='far':
                    contact(a,t,a,name)
                    cut=(lane==2)&(a['TEXCOORD_0'][:,1]<.75)
                    if cut.any():soften(a,t,cut,.020,.56)
                if name=='courier':hero[tier]=(a,t)
                if name=='gallery' and tier!='far':t=sweep(a,t,tier)
            elif label=='Brim' and name in ('archive','north12'):
                t=hat(a,t,name=='archive',tier)
            elif label=='PartnerLocks':
                if name=='north12': tucked(a,t)
                if name=='archive':
                    # Sweep the side part past the brow and tuck the braid
                    # inside the drape, not behind the exposed face.
                    p=a['POSITION']
                    before=p.copy()
                    x,y,z=p.T
                    crown=smooth(1.635,1.738,y)
                    z+=.012*crown*smooth(-.047,-.092,z)
                    x*=1.-.067*crown
                    if tier=="far":
                        x*=1.-.093*crown
                        z+=.009*crown*smooth(-.04,-.085,z)
                    normals(a,t,before)
                if name in ('archive','north12'):
                    under_wrap(a,t,name)
                # Preserve every accepted Kira position. The new tangent
                # field is continuous over almost-coincident card seams.
                soften(a,t,np.ones(len(lane),bool),.031,.71)
            elif label=='HairCards':
                if tier!='far':contact(*hero[tier],a,'courier')
                soften(a,t,(lane==2)&(a['TEXCOORD_0'][:,1]<.75),.012,.36)
            elif label=='PartnerScarf':
                t=collar(a,t,True,name)
            elif label=='Workwear' and name in ('archive','north12') and a['POSITION'][:,1].max()>1.406:
                t=collar(a,t,False,name)
            else:continue
            # Keep the immutable target accessors in the existing GLB.
            prim.update(d.prim(a,t,prim['material']))
    compact_document(d)
    d.g['asset']['generator']='negrWinter / cast 8'

def load(base,path,tmp):
    file=tmp/'before.glb'
    file.write_bytes(subprocess.check_output(['git','show',base+':'+str(path)],cwd=ROOT))
    return Doc(file),digest(file)

def main():
    output={}
    hero={}
    old=Path('assets/characters/cast7/geometry.json')
    ledger=json.loads(subprocess.check_output(['git','show',BASE+':'+str(old)],cwd=ROOT))
    with TemporaryDirectory() as td:
        tmp=Path(td)
        for name in [*LEADS,'hair',*SECONDARY]:
            for tier in ('mobile','pc','far'):
                folder='assets/characters/hero_v4' if name in ['courier','hair'] else 'assets/skins/v4/citizens'
                path=Path(folder)/tier/(name+'.glb')
                key=path.as_posix()
                donor,sha=load(BASE,path,tmp)
                assert ledger['outputs'][key]['sha256']==sha
                start=stats(donor)
                make(donor,name,tier,hero)
                result=tmp/'out.glb'
                donor.save(result)
                final=digest(result)
                output[key]=dict(sha256=final,source=sha,triangles=[start,stats(donor)],joints=len(joint_names(donor)))
                # The cumulative table still points at the original f32585b donor.
                row=ledger['outputs'][key]
                row['sha256']=final
                row['triangles'][1]=stats(donor)
                (ROOT/path).write_bytes(result.read_bytes())
                print(tier,name,start,stats(donor))
    (HERE/'fit.json').write_text(json.dumps(dict(base=BASE,outputs=output),indent=2,sort_keys=True)+'\n')
    (ROOT/old).write_text(json.dumps(ledger,indent=2,sort_keys=True)+'\n')

if __name__=='__main__':main()
