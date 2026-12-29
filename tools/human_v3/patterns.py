"""Fit licensed hm08 patterns to adult targets before Blender skinning.
Run with a folder of pinned base/rig/weight/target files, extracted CC0
packs and a temporary output folder. Only exposed skin islands are exported.
"""
from pathlib import Path
import hashlib, json, re, sys
import numpy as np
from scipy.spatial.transform import Rotation
from scipy.spatial import cKDTree

# role, pattern, cut, hair, boots, complexion, age blend, breadth, finishing
CUTS = ['male_casualsuit05','toigo_female_double-breasted_suit','male_casualsuit01',
        'toigo_male_double-breasted_suit','male_casualsuit06','male_casualsuit03',
        'male_worksuit01','female_elegantsuit01','male_elegantsuit01']
HAIR = ['short04','bob02','short01','short02','afro01','ponytail01','braid01','bob01']
SHOES = ['shoes01','shoes04','shoes05','shoes03']
SKINS = ['middleage_caucasian_male','young_asian_female','young_african_male','young_asian_male','middleage_african_female','young_caucasian_male']
CAST = [
 ('Winter',0,3,3,0,.41,1.06,'watchcap'),
 ('Winter',1,1,1,1,.28,.97,'cloche'),
 ('Winter',2,4,0,2,.14,1.02,'cowl'),
 ('Winter',0,0,1,3,.54,.95,'cowl'),
 ('Office',8,0,1,3,.24,.99,''),
 ('Office',1,7,1,4,.34,1.01,''),
 ('Office',4,4,2,2,.08,1.04,''),
 ('Office',5,2,0,5,.52,.94,''),
 ('Dock',6,2,3,3,.28,1.05,''),
 ('Dock',5,0,0,3,.57,1.01,''),
 ('Dock',1,5,1,1,.11,.96,''),
 ('Dock',4,3,2,5,.17,.97,''),
 ('Guild',5,2,3,0,.62,1.08,'forge'),
 ('Guild',7,6,1,4,.38,.98,'shawl'),
 ('Guild',2,0,0,3,.46,.94,'printer'),
 ('Guild',3,3,1,5,.58,1.05,'felt'),
 ('Courier',0,2,3,5,.26,1.,'courier')
]
ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / 'assets/human_v3'
RAW, KIT, TEMP = map(Path, sys.argv[1:4])
TEMP.mkdir(parents=True, exist_ok=True)
ledger = {}
def record(p):
    name = p.relative_to(KIT).as_posix() if KIT in p.parents else p.name
    if name not in ledger:
        ledger[name] = hashlib.sha256(p.read_bytes()).hexdigest()
    return p

def obj(path, body=False):
    points, tex, faces, loops = [], [], [], []
    group = ''
    for line in record(path).read_text(errors='replace').splitlines():
        a = line.split()
        if not a: continue
        if a[0]=='v': points.append(a[1:4])
        if a[0]=='vt': tex.append(a[1:3])
        if a[0]=='g': group = a[1]
        if a[0]=='f' and (not body or group=='body'):
            f,t = zip(*(map(int, pair.split('/')[:2]) for pair in a[1:]))
            for k in range(1,len(f)-1):
                faces.append((f[0],f[k],f[k+1]))
                loops.append((t[0],t[k],t[k+1]))
    return np.array(points,float), np.array(faces)-1, np.array(tex,float)[np.array(loops)-1]

def data(path):
    result = json.loads(record(path).read_text())
    assert result['license']=='CC0'
    return result

base, faces, loops = obj(RAW/'base.obj', True)
assert ledger['base.obj']=='8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c'
rig = data(RAW/'rig.json')
weights = np.zeros((len(base),13))
for bone, entries in data(RAW/'default_weights.mhw')['weights'].items():
    right = bone.endswith('.R')
    if bone.startswith(('upperarm',)): j=9+2*right
    elif bone.startswith(('lowerarm','wrist','finger','metacarpal')): j=10+2*right
    elif bone.startswith('upperleg'): j=3+3*right
    elif bone.startswith('lowerleg'): j=4+3*right
    elif bone.startswith(('foot','toe')): j=5+3*right
    elif bone.startswith(('spine05','root','pelvis')): j=0
    elif bone.startswith(('spine','clavicle','shoulder','breast','neck01')): j=1
    else: j=2
    for i,w in entries: weights[i,j]+=w
body = np.unique(faces)
def normalized(w):
    np.clip(w,0.,1.,out=w)
    return w/np.maximum(1e-9,w.sum(1,keepdims=True))
weights = normalized(weights)
# Missing helper weights inherit the closest weighted body surface.
missing = weights.sum(1)<.5
weights[missing] = weights[body[cKDTree(base[body]).query(base[missing])[1]]]
targets = {}
def morph(name):
    if name not in targets:
        p = record(RAW/(name+'.target'))
        assert 'CC0' in p.read_text()[:500]
        d = np.loadtxt(p)
        t = np.zeros_like(base)
        t[d[:,0].astype(int)]=d[:,1:]
        targets[name]=t
    return targets[name]

def proxy(folder, human):
    pattern = record(next(folder.glob('*.mhclo'))).read_text(errors='replace')
    assert 'CC0' in pattern, folder
    mesh = folder/re.search(r'^obj_file\s+(\S+)',pattern,re.M)[1]
    points,polys,uv = obj(mesh)
    scale = np.ones(3)
    for axis,a,b,d in re.findall(r'^([xyz])_scale +(\d+) +(\d+) +([.0-9]+)',pattern,re.M):
        k = 'xyz'.index(axis)
        scale[k] = abs(human[int(a),k]-human[int(b),k])/float(d)
    rows = []
    after = re.split(r'^verts\b[^\n]*',pattern,flags=re.M)[1]
    part = after.split('delete_verts')
    for line in part[0].splitlines():
        fields=line.split()
        if not fields or not fields[0].isdigit(): continue
        if len(fields)==1: fields=fields+['0','0','1','0','0','0','0','0']
        if len(fields)==9: rows.append(fields)
    rows=np.array(rows,float)
    assert len(rows)==len(points), (mesh,len(rows),len(points))
    ids, bary = rows[:,:3].astype(int), rows[:,3:6,None]
    v = (human[ids]*bary).sum(1)+rows[:,6:9]*scale
    w = normalized((weights[ids]*bary).sum(1))
    hide = np.zeros(len(base),bool)
    if len(part)>1:
        for a,b in re.findall(r'(\d+)(?:\s+-\s+(\d+))?',part[1]):
            hide[int(a):int(b or a)+1]=True
    return v,polys,uv,w,hide

def fit(index, spec):
    role,cut,hair,boots,skin,age,width,style = spec
    _,tone,sex = SKINS[skin].split('_')
    other = ['asian','african','caucasian'][index%3]
    share = .12+.045*(index%4)
    human = base.copy()
    for group,portion in [(tone,1-share),(other,share)]:
        for epoch,value in [('young',1-age),('old',age)]:
            human += morph(f'{group}-{sex}-{epoch}')*portion*value
    portraits = '--portraits' in sys.argv[4:]
    if portraits:
        sys.path.insert(0, str(ROOT/'tools/people_v4'))
        from portrait import sculpt
        sculpt(human, index, morph)
    def joint(name):
        return human[rig['joints'][rig['bones'][name]['head']]].mean(0)
    shoulder,elbow,wrist,hip,knee,ankle = [joint(k+'.L') for k in
        ['upperarm01','lowerarm01','wrist','upperleg01','lowerleg01','foot']]
    neck = joint('neck01')
    upper = human[body,1].max()
    # Common FK pivots preserve the 85 seat, ankle and locomotion contract.
    # Rotate the anatomical A-pose in bone space, never mirror one sleeve.
    def segment(p,a,b,c,d):
        axis = (b-a)/np.linalg.norm(b-a)
        goal = (d-c)/np.linalg.norm(d-c)
        cross = np.cross(axis,goal)
        q = Rotation.from_quat([*cross,1+np.dot(axis,goal)])
        local=p-a
        scale = np.linalg.norm(d-c)/np.linalg.norm(b-a)
        return c+q.apply(local*.1+np.outer(local@axis,axis)*(scale-.1))
    def deform(v,w):
        s=np.sign(v[:,0]); v=v.copy(); v[:,0]=abs(v[:,0])
        y=np.interp(v[:,1],[hip[1],shoulder[1],neck[1],upper],[.918,1.372,1.483,1.753])
        y+=np.minimum(0,v[:,1]-hip[1])*.1+np.maximum(0,v[:,1]-upper)*.1
        x=v[:,0]*.1*np.interp(y,[.91,1.36,1.5],[width,1.08*width,1.])
        z=-(v[:,2]-np.interp(y,[.91,1.4,1.57],[hip[2],shoulder[2],neck[2]+.21]))*.1
        out=np.stack([x,y,z],axis=1)*np.sum(w[:,:3],axis=1)[:,None]
        v[:,2]*=-1
        a,b,c,d,e,f=[p*[1,1,-1] for p in [shoulder,elbow,wrist,hip,knee,ankle]]
        def mix(i,j,value):
            return value*(w[:,i]+w[:,j])[:,None]
        # Preserve hand length beyond the wrist rather than scaling the fingers.
        arm=np.array([.209,1.372,0])
        hinge=np.array([.269,1.08,.02])
        grip=np.array([.286,.834,-.032])
        out+=mix(9,11,segment(v,a,b,arm,hinge))
        out+=mix(10,12,segment(v,b,c,hinge,grip))
        out+=mix(3,6,segment(v,d,e,np.array([.112,.918,0]),np.array([.112,.496,-.02])))
        out+=mix(4,7,segment(v,e,f,np.array([.112,.496,-.02]),np.array([.112,.108,-.014])))
        out+=mix(5,8,(v-f)*.1+[.112,.108,-.014])
        out[:,0]*=-s
        return out
    store={}
    def put(part,pts,fs,tex,w,lane,cell=-1):
        if cell>=0:
            tex=np.clip(tex,0.,1.)*.965+.0175
            tex=(tex+np.array([cell%4,3-cell//4]))*.25
        tex[:,:,0]=2*lane+.05+tex[:,:,0]*.9
        assert np.min(w[np.unique(fs)].sum(1))>.999
        for key,t in zip('pfuw',(pts,fs,tex,w)):
            store[part+key]=t.astype('i4' if key=='f' else 'f4')
    hide=np.zeros(len(base),bool)
    for key,path,lane,cell in [
        ('coat','clothes/'+CUTS[cut],0,-1), ('shoe','clothes/'+SHOES[boots],3,8+boots),
        ('hair','hair/'+HAIR[hair],2,hair), ('brow','eyebrows/eyebrow00'+str(1+index%2),2,12+index%2),
        ('eye','eyes/high-poly',4,14)]:
        v,fs,tex,w,hidden=proxy(KIT/path,human)
        if portraits and key=='eye':
            # hm08's transparent cornea lives on a separate UV island.
            # Opaque one-pass rendering used to cover the real iris with it.
            outer=np.linalg.norm(tex.mean(1)-[.92,.08],axis=1)<.1
            assert outer.sum()==980 and len(fs)==2040
            fs,tex=fs[~outer],tex[~outer]
        if key in ('coat','shoe'): hide|=hidden
        if key in ('eye','hair','brow'):
            w[:]=0; w[:,2]=1
        if key=='shoe':
            w[:]=0; w[np.arange(len(w)),np.where(v[:,0]>0,5,8)]=1
        pts=deform(v,w)
        if key=='shoe':
            pts[:,1]-=pts[:,1].min()-.003
            if cut!=7:
                # Pull sock tops inside trouser hems.
                tuck=np.clip((pts[:,1]-.085)/.058,0.,1.)*.44
                pts[:,0]+=(np.sign(pts[:,0])*.112-pts[:,0])*tuck
                pts[:,2]+=(-.023-pts[:,2])*tuck
        if style in ('cloche','felt') and key=='hair':
            tuck=np.clip((pts[:,1]-1.579)/.069,0,1)
            pts[:,0]*=1-.22*tuck
            pts[:,2]+=(-.025-pts[:,2])*.22*tuck
            pts[:,1]-=.035*tuck
        if portraits and key=='hair':
            x,y,z=pts.T
            if index==1:
                # Comb the short bob behind the cheekbones below the brim.
                locks=np.clip((1.674-y)/.075,0,1)*np.clip((-.012-z)/.038,0,1)
                z+=locks*.046
                x+=locks*np.sign(x)*np.maximum(.076-abs(x),0)
            if index==5:
                # Keep the asymmetric fringe but clear the bridge of the nose.
                locks=np.clip((1.723-y)/.093,0,1)*np.clip((-.06-z)/.044,0,1)
                x+=locks*.026
                y+=locks*.021
            if index==10:
                crown=np.clip((y-1.646)/.05,0,1)
                y+=.004*crown
                x*=1.+.028*crown
        if style=='watchcap' and key=='hair':
            keep=np.max(pts[fs,1],axis=1)<1.705
            fs,tex=fs[keep],tex[keep]
        put(key,pts,fs,tex,w,lane,cell)
    if style in ('felt','cloche'):
        path='fedora01' if style=='felt' else 'aethelraed_unraed_cloche_hat'
        v,fs,tex,w,_=proxy(KIT/'clothes'/path,human)
        w[:]=0; w[:,2]=1
        pts=deform(v,w)
        pts[:,[0,2]]*=1.115
        pts[:,1]+=.026
        put('hat',pts,fs,tex,w,7)
    # Keep authored deletion masks, plus a strict clothing underlay cut.
    # Never export the covered torso, hips, feet or interior helper geometry.
    pts=deform(human,weights)
    if portraits:
        # Store vertical and depth offsets in metres. Same fit as the neutral
        # pose, before Blender reduces the head and remaps the loops.
        blink = morph('eye-left-closure') + morph('eye-right-closure')
        for label, delta in [('lid', blink), ('speech', morph('mouth-open'))]:
            store[label] = (deform(human+delta,weights)-pts)[:,1:].astype('f4')
    keep=(~hide[faces]).any(axis=1)
    keep &= ((pts[:,1]>1.32)|(np.abs(pts[:,0])>.218)|
             ((cut==7)&(pts[:,1]<.63)))[faces].all(axis=1)
    keep &= (pts[faces,1]>.132).all(1)
    for name,mask in [('face',pts[faces,1].mean(1)>1.37),('hands',pts[faces,1].mean(1)<=1.37)]:
        part=keep&mask
        put(name,pts,faces[part],loops[part],weights,1)
    np.savez(TEMP/f'{index}.npz',**store)
    print(index,role,style,*(len(store[k]) for k in store if k.endswith('f')))
if __name__=='__main__':
    for i,spec in enumerate(CAST): fit(i,spec)
    (TEMP/'cast.json').write_text(json.dumps(CAST))
    (TEMP/'sources.json').write_text(json.dumps(ledger,sort_keys=True,indent=2))
