"""Fit the frozen clothed cast in metres. No remesh, retarget or rig replacement."""
import json
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

HERE = Path(__file__).resolve().parents[1]
ROOT = HERE.parents[2]
sys.path.insert(0,str(ROOT/'tools/characters_v6'))
from surface import Doc, digest, smooth, normals, FITS, LEADS, H, S, unit
from cast import compact_document, stats, joint_names, CUTS
from orbit import aperture

BASE = 'f32585ba2b8ba3955ffa0532d7da1b3a91fcb819'
# Jaw, chin projection, cheek fullness, alar spread, tip, brow, fissure tilt,
# upper / lower vermilion, asymmetry, neck breadth. Distances in mm.
PLANES = {
    'courier': (3.1,1.7,1.8,1.15,-1.5,1.7,.25,.8,.9,1.1,2.8),
    'north12': (2.6,-.9,3.2,-.4,1.6,.45,.8,.3,.8,-.9,.8),
    'gallery': (-1.3,.6,2.,.95,.85,1.1,.35,1.25,1.1,.73,-.5),
    'dispatch': (1.7,.9,2.6,.55,-.7,-.4,1.25,.82,.56,-.78,.5),
    'archive': (-1.1,1.65,-.6,-.72,1.45,1.5,-.85,-.6,.7,.81,-.9)
}
# Shoulder, midsection, bust depth, habitual shoulder drop, hand width.
FRAME = {
    'courier': (1.022,.975,1.016,3.,1.),
    'north12': (1.02,1.061,1.052,-3.,.95),
    'gallery': (.991,.966,1.023,4.,.94),
    'dispatch': (.986,.95,.96,-4.,.966),
    'archive': (1.012,1.016,1.027,2.,.955),
    'bakery': (1.016,1.09,1.065,4.,.96),
    'relay': (1.05,1.031,1.02,-6.,1.02),
    'broker': (.99,.951,.971,-2.,.97),
    'barista': (.978,1.026,1.044,3.,1.),
    'docks': (1.064,1.055,1.084,5.,1.038),
    'garden': (.97,1.1,1.06,-5.,.98),
    'smith': (1.047,1.066,1.075,6.,1.03),
    'market': (.965,.949,.975,-2.,.95),
}
SENIOR = {'garden':.74,'smith':.9,'relay':.41,'barista':.38,'market':.21}


def anatomy(p,name,label):
    # Same continuous fit for layers, eyes, brows, hardware and seams. No
    # movement of the sole, skeleton, palm anchor or shoulder mount.
    key = name if name in FRAME else 'courier'
    shoulder,waist,depth,drop,hand = FRAME[key]
    x,y,z = p.T*1000.
    r = abs(x)
    sign = np.sign(x)
    q = p.copy()*1000.
    jacket = smooth(725,923,y)*smooth(1510,1375,y)
    chest = smooth(1100,1370,y)
    q[:,0] += x*jacket*smooth(285,182,r)*((waist-1)*(1-chest)+(shoulder-1)*chest)
    q[:,2] += z*jacket*smooth(236,144,r)*(depth-1.)
    q[:,1] += drop*sign*smooth(62,172,r)*smooth(300,190,r)*jacket*chest
    # Taper from wrist to finger pads without moving the forearm contact.
    palm = smooth(850,732,y)*smooth(190,226,r)*smooth(585,650,y)
    q[:,0] += (x-sign*252.)*palm*(hand-1)
    q[:,2] += (z+49.)*palm*(hand-1)*.76
    # The Courier's brows live in a separate attachment. Apply his exact
    # brow displacement to their roots so a raised orbital ridge cannot
    # leave two isolated eyebrow tips floating above the temples.
    if name=='hair' and label=='HairCards':
        anchor = anatomy(p,'courier','Portrait')
        skin = (y<1680.) & (z<-67.) & (r<59.)
        q[skin] = anchor[skin]*1000.
    if name not in FRAME or label in ('PartnerLocks','Brim','HairCards','PartnerScarf'):
        return q*.001
    if name in PLANES:
        params = PLANES[name]
    else:
        j,c,h,b,t,l,*_ = FITS[key]
        params = ((j-1)*26,h*.55,(c-1)*38,b*.75,b,1.3*t,t,l,.45*l,drop*.22,(depth-1)*24)
    jaw,chin,cheek,wide,tip,brow,tilt,lip,lower,asym,neck = params
    age = SENIOR.get(name,0.)
    adult = name in ('north12','dispatch','archive','gallery','bakery','barista','market')
    ey = 1638.5 if adult else 1628.4
    my = 1565. if adult else 1549.
    ny = 1597. if adult else 1585.
    cy = 1537. if adult else 1518.
    front = smooth(-18,-79,z)*smooth(89,67,r)
    def w(cx,cy,rx,ry):
        return front*np.exp(-((r-cx)/rx)**2-((y-cy)/ry)**2)
    plane = w(47,ey-29,23,19)
    angle = w(49,cy+19,29,23)
    corner = w(22,my,8,8)
    # Asymmetry follows the full orbit, never moves the lid in isolation.
    orbit = w(33,ey,24,18)
    q[:,0] += sign*(jaw*angle + cheek*plane*.68 + wide*w(13,ny-6,7,7))
    q[:,0] += asym*(.83*w(0,ny,13,23)+.62*w(0,cy,25,17))
    q[:,1] += (sign*.61*asym+tilt)*w(43,ey,17,13)
    q[:,1] += sign*asym*(w(37,ey+19,21,7)+corner*.91)
    q[:,1] -= age*(w(34,my+1,16,21)*2.1+w(35,ey-11,23,7)*1.3)
    q[:,2] -= (chin*w(0,cy,24,14)+cheek*plane + (.9+age)*w(33,ey-13,24,5)
               -(1.3+age)*w(45,my+14,14,22) + brow*w(26,ey+18,31,8)
               - .62*orbit + tip*w(0,ny,10,12) - .91*w(9,ny-8,4,3)
               + .82*w(14,ny-6,5,6) + .55*w(4,my+14,2.8,7)
               + lip*w(6,my+6,12,3.7) + lower*w(0,my-5,16,4.1)
               - .65*w(0,my,21,1.45) - .86*corner
               - (.63+age)*w(21,my+14,4,12) - .81*w(0,my-14,17,4))
    # Neck tendons and throat stop below the mandible.
    q[:,0] += sign*neck*smooth(25,44,r)*smooth(72,51,r)*smooth(1380,1450,y)*smooth(1540,1490,y)
    q[:,2] -= (1.5 if adult else 3.)*w(0,1470,13,20)+1.65*w(26+(y-1470)*.21,1473,6,52)
    if name=='gallery':
        # Preserve every bob vertex. Fit the scalp under the existing part.
        scalp = smooth(1630,1680,y)*smooth(24,58,r)*smooth(-90,-37,z)
        q[:,0] -= sign*scalp*6.
        q[:,1] -= smooth(1658,1733,y)*3.3
    return q*.001


def hair(q, name, label, lane, uv):
    x,y,z = q.copy().T
    if label=='Brim' and name=='north12':
        a = smooth(1.671,1.80,y)
        q[:,1] -= .025*a+.004*smooth(-.093,.091,x)
        band = smooth(1.699,1.684,y)
        q[:,0] *= .976-.022*band
        q[:,2] += .004*band*smooth(-.055,-.122,z)
        q[:,2] += .006*smooth(-.045,-.128,z)
    if label=='PartnerLocks' and name=='north12':
        # Tuck the roots under the wool roll. Ease in behind the ear.
        q[:,0] *= 1.-.155*smooth(1.576,1.674,y)
        q[:,2] += .021*smooth(-.04,-.111,z)*smooth(1.57,1.66,y)
        q[:,1] -= .014*smooth(1.6,1.708,y)
        tip = smooth(1.57,1.45,y)
        q[:,1] += tip*(.012*np.sin(x*188+z*96)+.004*np.cos(z*317))
        q[:,0] += .012*tip
    if label=='PartnerLocks' and name=='archive':
        q[:,2] += .008*smooth(-.061,-.113,z)*smooth(1.631,1.668,y)
    if label=='Brim' and name=='archive':
        q[:,0] *= 1.-.036*smooth(1.43,1.64,y)
        q[:,1] -= .013*smooth(1.67,1.81,y)
    if label=='HairCards':
        q[:,1] += (.005+.05*x)*smooth(1.673,1.75,y)
        q[:,0] -= .007*smooth(1.678,1.758,y)
    if label=='Resident' and name=='dispatch':
        tail = (lane==2)*smooth(.035,.092,z)*smooth(1.729,1.56,y)
        q[:,0] += .021*tail
        q[:,2] += .012*tail
    # Soften inner brow peaks while retaining their projected thickness.
    if label in ('Resident','North12','HairCards'):
        brow = (lane==2)&(uv[:,1]>.755)
        q[brow,1] += .0024*(smooth(.012,.043,abs(x[brow]))-.56)
        q[brow,2] -= .0016
        q[brow,0] *= .978
    return q


def sculpt(a,t,name,label):
    p = a['POSITION']
    lane = a['TEXCOORD_0'][:,0]//2 if 'TEXCOORD_0' in a else np.full(len(p),-1)
    q = anatomy(p,name,label)
    if 'TEXCOORD_0' in a:
        q = hair(q,name,label,lane,a['TEXCOORD_0'])
    if label=='PartnerLocks' and name=='gallery':
        return
    # Compression folds die before real cuffs and attachments. The sleeve
    # bends with the same elbow weights as the front and reverse darts.
    if label in ('Jacket','Resident','North12','Downward'):
        x,y,z = q.copy().T
        roll = (lane==0)*smooth(.19,.246,abs(x))*np.exp(-((y-1.082)/.104)**2)
        leg = (lane==0)*np.exp(-((y-.456)/.092)**2)
        phase = 104*y+18*x-19*z
        fold = np.sin(phase)+.34*np.sin(2.*phase+.51)
        q[:,0] += .0026*roll*fold*np.sign(x)
        q[:,2] += np.sign(z)*smooth(.016,.046,abs(z))*(.0035*roll*fold+.0025*leg*np.sin(105*y+17*x))
    a['POSITION'] = q.astype(np.float32)
    normals(a,t,p)
    if 'TEXCOORD_1' in a and name in LEADS:
        # Full closure used to leave small triangular holes at the canthi.
        # Retract just the globe during Blink, never enlarge the open lid.
        a['TEXCOORD_1'][lane==4,1]=.5+.0065*12


def lashes(a,t,side,tear=False):
    """Trace each actual lid from the depth discontinuity, retain head weights."""
    from scipy.ndimage import gaussian_filter1d
    x,y,vis,skin,cornea = aperture(a,t,side)
    valid = np.where(vis.sum(1)>7)[0]
    assert len(valid)>19
    slots = np.linspace(valid[0],valid[-1],23).round().astype(int)
    if tear:
        slots = slots[:10]
    def row(mask):
        return np.max(np.where(mask,np.arange(len(y)),0)) if not tear else np.min(np.where(mask,np.arange(len(y)),len(y)-1))
    edge = np.array([row(vis[k]) for k in slots])
    # Place the roots on the first ring of skin above or below the eye.
    base = y[edge]+(-.00027 if tear else .00037)
    depth = np.array([min(cornea[k,j],skin[k,j+(-2 if tear else 2)]) for k,j in zip(slots,edge)])
    z = gaussian_filter1d(depth,1.12)-.00024
    height = gaussian_filter1d(base,.90)
    X = side*x[slots]
    phase = np.linspace(0,1,len(X))
    width = .15+.85*np.sin(phase*np.pi)**.55
    strips = []
    # Tapered root and bevel. Separate tapered tips, no blended alpha shells.
    for dy,dz in ((-.22,.14),(.18,-.26),(.59,.18)):
        strips.append(np.column_stack([X,height+.001*dy*width,z+.001*dz*width]))
    size = len(X)
    tris = []
    for i in range(size-1):
        for j in (i,i+size):
            tris.extend([[j,j+1,j+size],[j+size,j+1,j+size+1]])
    closed = height if tear else np.array([y[np.argmax(vis[k])] for k in slots])+.00036
    blink = np.column_stack([X*0,closed-height,np.full(size,.00022 if tear else -.00036)])
    delta = [blink]*3
    if not tear:
        row1 = strips[1]
        for k in range(2,size-2):
            length = width[k]*(.00232+.00067*(k%3))
            root = row1[k]
            mid = root+[.00031*side,length*.17,-length*.58]
            tip = root+[.00095*side,length*.55,-length]
            j = 3*size+5*(k-2)
            strips.append(np.array([root,root+[.00045*side,0,0],mid,mid+[.00026*side,0,0],tip]))
            dz = np.tile(blink[k],(5,1))
            dz[2:,1] -= [length*.33,length*.33,length*.91]
            delta.append(dz)
            tris.extend([[j,j+1,j+2],[j+1,j+3,j+2],[j+2,j+3,j+4]])
    p = np.vstack(strips)
    tri = np.array(tris)
    if side>0:
        tri=tri[:,::-1]
    weights = np.where(a['TEXCOORD_0'][:,0]//2==4)[0][0]
    shift = np.vstack(delta)
    attr = dict(POSITION=p, NORMAL=np.tile([0,0,-1.],(len(p),1)),
                TEXCOORD_0=np.column_stack([18.05+.84*(p[:,0]*side-.01)/.044,
                                           np.full(len(p),.78 if tear else .2)]),
                TEXCOORD_1=shift[:,1:]*12+[.25,.5])
    for key in ('JOINTS_0','WEIGHTS_0'):
        attr[key]=np.tile(a[key][weights],(len(p),1))
    return attr,tri,shift


def stitch(a,t,b,u):
    return {k:np.vstack([v,b[k]]) for k,v in a.items()},np.vstack([t,u+len(a['POSITION'])])


def both(a,t,tear=False):
    aa,lt,left = lashes(a,t,-1,tear)
    bb,rt,right = lashes(a,t,1,tear)
    return (*stitch(aa,lt,bb,rt),np.vstack([left,right]))


def stage(d,name,tier,tmp):
    bake = name in FRAME and tier!='far'
    batch = []
    for node in d.g['nodes']:
        if 'mesh' not in node: continue
        label = node['name']
        for prim in d.g['meshes'][node['mesh']]['primitives']:
            a = {k:d.read(i) for k,i in prim['attributes'].items()}
            t = d.read(prim['indices']).astype(int).reshape(-1,3)
            material = d.g['materials'][prim['material']]
            kind = material['name']
            main = kind=='Wardrobe' and label in ('Portrait','Resident','North12')
            shapes = [{k:d.read(i) for k,i in group.items()} for group in prim.get('targets',[])]
            if label=='Waterline':
                tear = kind=='Tear'
                a,t,blink = both(*head,tear)
                del a['TEXCOORD_1']
                shapes=[{'POSITION':blink}]
                material.update(doubleSided=True)
                if tear:
                    material['pbrMetallicRoughness'].update(baseColorFactor=[.23,.094,.063,1.],roughnessFactor=.21,metallicFactor=0.)
            else:
                sculpt(a,t,name,label)
                if main and name in LEADS and tier!='far':
                    if tier=='mobile' and name in ('north12','dispatch','archive'):
                        uv = a['TEXCOORD_1']
                        x,y,z = a['POSITION'].T
                        lid = (a['TEXCOORD_0'][:,0]//2==1)&(uv[:,0]>.01)&(uv[:,0]<.5)&(y>1.6)
                        gain = .44*np.exp(-((abs(x)-.019)/.008)**2) if name=='north12' else .105
                        step = np.clip((uv[:,0]-.25)*(1.+gain),-.19,.19)
                        uv[lid,0] = .25+step[lid]
                        if shapes:
                            shapes[0]['POSITION'][lid,1]=step[lid]/12.
                    head=(a,t)
                    if shapes:
                        ball = a['TEXCOORD_0'][:,0]//2==4
                        shapes[0]['POSITION'][ball,2]=.0065
                    else:
                        for tear in [False,True]:
                            v,tri,_ = both(*head,tear)
                            a,t=stitch(a,t,v,tri)
                if main and bake:
                    # Keep anatomical shading on the existing skinned draw.
                    lane = a['TEXCOORD_0'][:,0]//2
                    use = ((lane==1)|(lane==4)|(lane==0))
                    mask = use & (a['POSITION'][:,1]>.61)
                    heavy = (a['POSITION'][:,1]>1.4) | (lane==0)
                    mask &= heavy | (lane==1)
                    probe = tmp/(name+'-'+tier+'.bake.npz')
                    batch.append((prim,a,t,shapes,probe))
                    continue
            emit(d,prim,a,t,shapes)
    if batch:
        prim,a,t,shapes,probe = batch[0]
        # Avoid distant hair-card islands occluding the forehead. Include
        # nearby opaque hat, collar and shoulder pieces in the BVH.
        points = [a['POSITION']]
        indices = [t[use[t].all(1)]]
        for label,b,u in d.pieces():
            if label not in ('Brim','Workwear','PartnerScarf'): continue
            indices.append(u+sum(map(len,points)))
            points.append(b['POSITION'])
        np.savez(probe,p=np.vstack(points),n=a['NORMAL'],t=np.vstack(indices),use=mask)
    return batch


def emit(d,prim,a,t,shapes):
    for tag,array in a.items():
        assert np.isfinite(array).all(),tag
    assert np.max(np.abs(a['WEIGHTS_0'].sum(1)-1))<.002
    assert t.max()<len(a['POSITION']) and t.min()>=0
    prim.update(d.prim(a,t,prim['material']))
    if shapes:
        prim['targets']=[{k:d.put(v,k) for k,v in x.items()} for x in shapes]


def complete(d,batch):
    for prim,a,t,shapes,path in batch:
        raw = np.load(path.with_suffix('.npy'))[:len(a['POSITION'])]
        count = len(raw)
        neighbors = t[:,[1,2,0]].ravel()
        # Smooth the sample noise along topology, not across adjacent lips.
        visibility = (np.bincount(t.ravel(),raw[neighbors],minlength=count)+raw*3)/(np.bincount(t.ravel(),minlength=count)+3.)
        tone = np.ones((count,4))
        tone[:,0] = np.clip(visibility,0,1)
        # Rest-space cheek and jaw masks for identity offsets. Zero near
        # the eyes, ears, neck join and fingertips. Skinning rotates normals.
        x,y,z = a['POSITION'].T
        skin = (a['TEXCOORD_0'][:,0]//2==1)*smooth(-.04,-.094,z)
        tone[:,1] = skin*np.exp(-((abs(x)-.044)/.022)**2-((y-1.558)/.025)**2)
        tone[:,2] = skin*np.exp(-((abs(x)-.039)/.018)**2-((y-1.602)/.013)**2)
        tone[:,3] = 0.
        a['COLOR_0']=tone
        emit(d,prim,a,t,shapes)
    compact_document(d)
    d.g['asset']['generator']='negrWinter / cast 7'


def main():
    blender = sys.argv[1]
    ledger = {}
    with TemporaryDirectory() as folder:
        tmp = Path(folder)
        queue = []
        for name in [*FRAME,'hair','lower',*CUTS]:
            directory = H if name in ('courier','hair','lower') else S if name in CUTS else S/'citizens'
            for tier in ('mobile','pc','far'):
                dest = directory/tier/(name+'.glb')
                if not dest.exists():continue
                rel = dest.relative_to(ROOT).as_posix()
                src = tmp/'frozen.glb'
                src.write_bytes(subprocess.check_output(['git','show',BASE+':'+rel],cwd=ROOT))
                d = Doc(src)
                before = stats(d)
                batch = stage(d,name,tier,tmp)
                queue.append((d,batch,rel,digest(src),before))
        subprocess.run([blender,'-b','-t','2','--python-exit-code','1','-P',
                        str(HERE/'source/occlusion.py'),'--',str(tmp)],check=True)
        for d,batch,rel,original,before in queue:
            complete(d,batch)
            out = tmp/'model.glb'
            d.save(out)
            destination = ROOT/rel
            ledger[rel]=dict(source=original,sha256=digest(out),triangles=[before,stats(d)],joints=len(joint_names(d)))
            update = destination.with_suffix('.part')
            update.write_bytes(out.read_bytes())
            update.replace(destination)
    (HERE/'geometry.json').write_text(json.dumps(dict(base=BASE,outputs=ledger),indent=2,sort_keys=True)+'\n')


if __name__=='__main__':
    main()
