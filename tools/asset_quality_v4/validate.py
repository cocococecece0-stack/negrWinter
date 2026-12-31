"""Offline glTF + source and import audit. No runtime catalogue edits."""
import argparse
from collections import Counter
from PIL import Image
from fleet import *
from tailor import people, cuts

report=R/'docs/handoff/assets_v4/budgets.json'
layout=json.loads((H/'rig.json').read_text())
fleet=json.loads((V/'fleet.json').read_text())
sources=json.loads((H/'sources.json').read_text())
joint_names=[v['name'] for v in layout['rest']]

def provenance(path,tier):
    if V in path.parents:
        donor=fleet[path.parent.name]['candidates'][tier]
        assert digest(path)==donor['sha256_v4']
        assert digest(R/donor['input'])==donor['sha256']
        return donor['input']+(' + assets/transport/road/v3/voyage/'+tier+'.glb'
            if tier!='far' and path.parent.name in keys[4:] else '')
    if C in path.parents:return 'original/mechanisms.py'
    if path.stem.endswith('_fp') or path.stem=='hands':return 'assets/human_v3/'+tier+'/palms.glb'
    i=next((i for i,key in people.items() if key==path.stem),16)
    return 'assets/'+('human_v3/mobile_far' if tier=='far' else 'people_v4/'+tier)+'/%02d.glb'%i

def inspect(path):
    d=Doc(path);g=d.g
    tier=next(i for i in profiles if i in path.parts or path.stem==i)
    row=Counter()
    joints=[];names=set()
    for node in g['nodes']:
        assert np.allclose(node.get('scale',[1,1,1]),1)
        assert np.isfinite(node.get('translation',[0,0,0])).all()
        assert node['name'] not in names,(path,node['name'])
        names.add(node['name'])
    if g.get('skins'):
        skin=g['skins'][0]
        joints=[g['nodes'][j]['name'] for j in skin['joints']]
        binds=d.read(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
        assert len(binds)==len(joints)
        if H in path.parents or 'citizens' not in path.parts or (path.stem=='north12' and tier!='far'):
            assert joints==joint_names
            assert np.allclose(binds@np.array([r['world'] for r in layout['rest']]),np.eye(4),atol=3e-5)
    for mesh in g['meshes']:
        for prim in mesh['primitives']:
            assert 0<=prim['material']<len(g['materials'])
            for shape in prim.get('targets',[]):
                assert np.isfinite(d.read(shape['POSITION'])).all()
    for name,a,t in d.pieces():
        x=a['POSITION'];uv=a['TEXCOORD_0']
        assert t.min()>=0 and t.max()<len(x) and np.max(abs(x))<12
        assert all(len(v)==len(x) and np.isfinite(v).all() for v in a.values())
        assert np.max(abs(np.linalg.norm(a['NORMAL'],axis=1)-1))<.01
        if 'JOINTS_0' in a:
            w=a['WEIGHTS_0']
            assert w.min()>=0 and w.shape[1]<=4 and abs(w.sum(1)-1).max()<.003
            assert a['JOINTS_0'].max()<len(joints) and 'JOINTS_1' not in a
        u,v,w=uv[t].transpose(1,0,2)
        det=(v-u)[:,0]*(w-u)[:,1]-(v-u)[:,1]*(w-u)[:,0]
        # Whole coincident UV triangles, regardless of winding, per primitive.
        # Deliberate stacking is common for symmetric panels, glove parts and trim.
        q=np.round(uv[t],6)
        k=np.lexsort((q[:,:,1],q[:,:,0]),axis=1)
        q=q[np.arange(len(t))[:,None],k].reshape(-1,6)
        row.update(tris=len(t),surfaces=1,verts=len(x),uv_flat=int((abs(det)<1e-11).sum()),
                   uv_reused=len(t)-len(np.unique(q,axis=0)),flat=int((area(x,t)<1e-10).sum()))
    if V in path.parents:
        key=path.parent.name
        assert spec(key)==fleet[key]['contract']
        required=set('Coach Trim Panes Beam Tail RimL RimR HubL HubR DriverEye HingeL HingeR ColumnDatum'.split())
        if tier=="far" and key=="pacific":required.remove("Trim")  # native far has no cabin
        required.update(n for n,_,_ in Doc(source(key)/(tier+".glb")).pieces() if n!="Plate")
        if tier!='far':
            required.update('LightL LightR LeafL LeafR InnerL InnerR Plate PlateSurround Steer'.split())
            if key in keys[4:]:required.add('Reveal_'+key)
        assert required<=names,(path,required-names)
        for node in g['nodes']:
            for label,ref in [('DriverEye','eye'),('ColumnDatum','column'),('HingeR','hinge'),('HingeL','hinge')]:
                if node['name']==label:
                    sign=[-1,1,1] if label=='HingeL' else [1,1,1]
                    assert np.allclose(node['translation'],np.array(spec(key)[ref])*sign)
    if path.stem=='wings':
        for side,s in [('L',-1),('R',1)]:
            socket=next(r for r in layout['rest'] if r['name']=='wing_'+side.lower())
            pt=next(r for r in g['nodes'] if r['name']=='Shoulder'+side)
            assert np.allclose(np.array(socket['world'])[:3,3],pt['translation'])
            assert 'Elbow'+side in names and 'Tip'+side in names
    return dict(row,tier=tier,meshes=len(g['meshes']),joints=len(joints),materials=len(g['materials']),
                sha256=digest(path),source=provenance(path,tier))

def textures():
    items={}
    for path in [V/'M481.png']+[R/'assets'/p for p in sources if p.endswith(('.jpg','.png'))]:
        im=Image.open(path)
        p=path.relative_to(R)
        imp=Path(str(path)+'.import').read_text()
        role='GL' if '_gl' in path.stem else 'ORM' if '_orm' in path.stem or 'arm' in path.stem else 'sRGB'
        # Pinned CARLA liner_gl is UE source. Godot converts its Y at import.
        inverted='process/normal_map_invert_y=true' in imp
        assert inverted==(path.name=='liner_gl.png'),p
        assert max(im.size)<=2048,(p,im.size)
        items[str(p)]=[role,*im.size,inverted,'mipmaps/generate=true' in imp,'path.astc=' in imp,'path.bptc=' in imp]
    return items

def audit():
    for name,sha in sources.items():assert digest(R/'assets'/name)==sha,name
    models={}
    for root in [H,S,C,V]:
        for path in sorted(root.rglob('*.glb')):
            assert Path(str(path)+'.import').exists()
            models[str(path.relative_to(R))]=inspect(path)
    maps=textures()
    print(len(models),'models,',len(maps),'bindings. Total triangle audit')
    for tier in profiles:
        print(tier,{k:sum(m[k] for m in models.values() if m['tier']==tier)
               for k in ['tris','flat','uv_flat','uv_reused']})
    return dict(revision='nw4.1',units='metres +Y up -Z forward',models=models,
                texture_fields=['role','width','height','invert_on_import','mip','astc','bptc'],maps=maps)

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--write',action='store_true')
    args=parser.parse_args()
    data=json.dumps(audit(),sort_keys=True,indent=1)+'\n'
    if args.write:report.write_text(data)
    else:assert report.read_text()==data,'changed inputs or budgets'
