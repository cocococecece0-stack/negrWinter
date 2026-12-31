"""Rebuild the cast on top of the exact vetted Wave 6 inputs, never the
previous output. Use the skin/attachment GLBs as containers, not auto-rig."""
import argparse
from pathlib import Path
import json
import subprocess
import copy
from surface import Doc, unit, R, H, S, digest, silhouette, refine, normals, LEADS, FITS, smooth
import numpy as np
from mesh import compact, Draw
import tailor

BASE = '7d2b5ed810a3d63a571a3ec716bb3c6da289c6bd'
HEAD = {'north12':1, 'gallery':5, 'archive':13}
CUTS = ('frost','harbor','monsoon','vesper','aviator')


def joint_names(doc):
    return [doc.g['nodes'][idx]['name'] for idx in doc.g['skins'][0]['joints']]


def select(a, t, mask):
    return compact(a, t[mask])


def combine(a, b):
    h, tri = a
    v, idx = b
    return ({k:np.concatenate([h[k], v[k]]) for k in h}, np.vstack([tri, idx+len(h['POSITION'])]))


def transplant(d, a, t, name, tier):
    """Use the female hm08 targets, keeping the b98d7a4 fitted accessories.
    No splicing through triangles or changed inverse binds. Neck overlap
    stays under the original collar. Preserve the blink and mouth deltas."""
    def source(who):
        cast = tailor.load(tier, who)
        _, v, idx = next(cast.pieces())
        remap = np.array([joint_names(d).index(label) for label in joint_names(cast)])
        v['JOINTS_0'] = remap[v['JOINTS_0']]
        return v, idx
    def bands(v, idx):
        lane = v['TEXCOORD_0'][idx[:,0],0]//2
        brow = (lane==2) & (v['TEXCOORD_0'][idx[:,0],1]>.5)
        return lane, brow | (lane==4) | ((lane==1) & (v['POSITION'][idx,1].mean(1)>1.32))
    if name=='dispatch':
        # The shipyard suit, heavy boots and rolled cuffs replace the
        # gallery pattern. Keep Mei's exact ponytail and face.
        v, idx = source(8)
        l, _ = bands(a,t)
        new, _ = bands(v,idx)
        return combine(select(a,t,~np.isin(l,[0,3])),select(v,idx,np.isin(new,[0,3])))
    if name not in HEAD:
        return a,t
    v, idx = source(HEAD[name])
    l, face = bands(a,t)
    new, use = bands(v,idx)
    if name=='gallery':
        # Exchange the entire T-shirt and male shoulder block. Keep the
        # separately fitted asymmetric bob and the hardware attachment.
        return select(v,idx,(new!=2) | use)
    if name=='north12':
        # Hide the old exposed inner satin roll under fitted wool.
        face |= (l==5) & (a['POSITION'][t,1].min(1)>1.37)
    return combine(select(a,t,~face),select(v,idx,use))


def round_gallery_crown(p):
    """Soften the tall point of the fitted bob, keeping the frontal
    hairline and side locks in their source position. Skin crown is 1.753 m;
    retain fitted hair clearance above that, with the tip at ~1.769 m."""
    peak = smooth(1.711,1.777,p[:,1].copy())
    p[:,0] *= 1. + .18*peak
    p[:,1] -= .010*peak


def groom(a, name):
    p = a['POSITION']
    x,y,z = p.copy().T
    if name=='north12':
        # Tuck the long side sweep behind both cheeks. The fringe used to
        # cover the entire right eye at conversation distance.
        fringe = smooth(-.048,-.106,z)*smooth(1.715,1.663,y)
        p[:,0] += np.sign(x)*np.maximum(.071-abs(x),0)*fringe
        p[:,2] += (.022+.014*smooth(1.665,1.53,y))*fringe
        p[:,0] *= 1-.21*smooth(1.654,1.695,y)
        p[:,2] *= 1-.20*smooth(1.654,1.695,y)
        p[:,1] += .028*smooth(-.057,-.108,z)*smooth(1.75,1.64,y)
    if name=='gallery':
        # The replacement crown is smaller. Close the part, sweep one side
        # behind the ear and let the far lock fall to the coat collar.
        front = smooth(-.052,-.105,z)
        p[:,1] += .036*front*smooth(1.74,1.658,y)
        p[:,0] += np.sign(x)*np.maximum(.064-abs(x),0)*front*smooth(1.69,1.624,y)
        p[:,0] *= 1.045
        p[:,2] = (z+.022)*1.05-.022
        p[:,1] += .018*smooth(1.64,1.73,y)
        p[:,2] += .029*smooth(1.666,1.54,y)*smooth(.018,.067,x)
        round_gallery_crown(p)
    if name=='archive':
        p[:,1] += .019*smooth(-.055,-.113,z)*smooth(1.74,1.65,y)
        p[:,2] += .019*smooth(1.681,1.55,y)*smooth(-.035,-.106,z)
        p[:,0] *= 1+.09*smooth(1.66,1.57,y)


def folds(p, lanes, name):
    x,y,z = p.copy().T
    r = abs(x)
    # Compression at the waist and elbow, two oblique darts and a softened
    # knee break over the boot. Edge envelopes keep the adjacent pieces fitted.
    coat = (lanes==0) * smooth(.75,.9,y)*smooth(1.455,1.34,y)
    elbow = smooth(.18,.238,r)*np.exp(-((y-1.164)/.092)**2)
    belly = smooth(.205,.157,r)*np.exp(-((y-1.06)/.177)**2)
    size = {'frost':1.22,'monsoon':.7,'vesper':.86,'harbor':.96}.get(name,.87)
    tuck = size*coat*(.0052*elbow*np.sin(92*y+23*z+12*x)
                     +.0044*belly*np.cos(52*y-11*x+18*r))
    p[:,2] += smooth(0,.067,abs(z))*np.sign(z)*tuck
    p[:,0] += .53*np.sign(x)*tuck
    knee = np.exp(-((y-.518)/.11)**2)
    p[:,2] += (lanes==0)*.0038*knee*np.sin(68*y-22*x)
    # A soft ridge over the toe seam, held clear of the floor.
    p[:,1] += (lanes==3)*smooth(.028,.071,y)*.004*np.exp(-((z+.129)/.016)**2)


def compact_document(doc):
    """Drop superseded mesh arrays, preserve skeleton and bind indices."""
    g = doc.g
    assert not g.get('animations') and not g.get('images')
    keep = Doc()
    def move(i):
        src = g['accessors'][i]
        sv = g['bufferViews'][src['bufferView']]
        keep.buf += bytes(-len(keep.buf)%4)
        view = dict(sv, byteOffset=len(keep.buf))
        start = sv.get('byteOffset',0)
        keep.buf += doc.buf[start:start+sv['byteLength']]
        keep.g['accessors'].append(dict(src,bufferView=len(keep.g['bufferViews'])))
        keep.g['bufferViews'].append(view)
        return len(keep.g['accessors'])-1
    for skin in g['skins']:
        skin['inverseBindMatrices'] = move(skin['inverseBindMatrices'])
    for mesh in g['meshes']:
        for prim in mesh['primitives']:
            prim['indices'] = move(prim['indices'])
            for fields in [prim['attributes']]+prim.get('targets',[]):
                for k in fields:
                    fields[k] = move(fields[k])
    for k in ('accessors','bufferViews'):
        g[k] = keep.g[k]
    doc.buf = keep.buf
    g['asset']['generator'] = 'negrWinter / fitted cast 6'


def rebuild(d, name, tier):
    for node in list(d.g['nodes']):
        if 'mesh' not in node: continue
        label = node['name']
        mesh = d.g['meshes'][node['mesh']]
        for prim in mesh['primitives']:
            a = {k:d.read(i) for k,i in prim['attributes'].items()}
            t = d.read(prim['indices']).astype(int).reshape(-1,3)
            wardrobe = d.g['materials'][prim['material']]['name']=='Wardrobe'
            main = wardrobe and label in ('Resident','Portrait','North12','Jacket','Downward')
            if main:
                a,t = transplant(d,a,t,name,tier)
                if tier!='far':
                    a,t = refine(a,t,name in LEADS+CUTS,tier=='pc',name=='lower')
            old = a['POSITION'].copy()
            if name in FITS:
                a['POSITION'] = silhouette(old,name)
            if label=='PartnerLocks':
                groom(a,name)
            if label=='PartnerScarf' and name=='north12':
                a['POSITION'][:,1] += .018
            if label=='Brim' and name=='north12':
                a['POSITION'][:,1] += .012*smooth(1.78,1.65,old[:,1])
            if main:
                folds(a['POSITION'], a['TEXCOORD_0'][:,0]//2, name)
                if name=='north12' and tier!='far':
                    new_eye = a
            if label=='Waterline' and name=='north12':
                # Catch and lid translate to the new cornea.
                src = new_eye['POSITION'][new_eye['TEXCOORD_0'][:,0]//2==4]
                p = a['POSITION']
                for side in (-1,1):
                    eye = src[src[:,0]*side>0]
                    c = (eye.min(0)+eye.max(0))*.5
                    p[p[:,0]*side>0] += [c[0]-side*.0294,c[1]-1.6293,eye[:,2].min()+.1079]
            if label=='Waterline':
                for k,idx in prim['attributes'].items():
                    prim['attributes'][k] = d.put(a[k],k)
                continue
            if np.array_equal(a['POSITION'],old) and not main:continue
            normals(a,t,old)
            morphs = tailor.shapes(a) if prim.get('targets') else None
            prim.update(d.prim(a,t,prim['material'],morphs))
    return d


def stats(d):
    return sum(len(t) for _,_,t in d.pieces())


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--work',type=Path,required=True)
    parser.add_argument('--only',nargs='*',default=[])
    parser.add_argument('--tailored',action='store_true')
    args=parser.parse_args()
    args.work.mkdir(exist_ok=True,parents=True)
    manifest={}
    for name in list(FITS)+list(CUTS)+['lower']:
        if args.only and name not in args.only: continue
        folder = H if name in ('courier','lower') else S if name in CUTS else S/'citizens'
        for tier in ('mobile','pc','far'):
            path = folder/tier/(name+'.glb')
            rel = path.relative_to(R)
            src = args.work/(name+'-'+tier+'.input')
            src.write_bytes(subprocess.check_output(['git','show',BASE+':'+str(rel)],cwd=R))
            d = Doc(src)
            out = rebuild(copy.deepcopy(d),name,tier)
            stage = args.work/(name+'-'+tier+'.glb')
            if args.tailored:
                from finish import decorate
                decorate(out, args.work,name,tier)
            compact_document(out)
            out.save(stage)
            # Atomic replacement also makes shared worktree blobs safe.
            temp = path.with_suffix('.part')
            temp.write_bytes(stage.read_bytes())
            temp.replace(path)
            manifest[str(rel)] = dict(source=digest(src), sha256=digest(path),
                                      tris=[stats(d),stats(out)],joints=len(joint_names(d)))
        print(name, manifest[str((folder/'mobile'/(name+'.glb')).relative_to(R))]['tris'],flush=True)
    if not args.only:
        (H/'cast6.json').write_text(json.dumps(dict(base=BASE,outputs=manifest),indent=2,sort_keys=True)+'\n')

if __name__=='__main__':
    main()
