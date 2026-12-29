"""CC0 MakeHuman hand, weighted for a continuous three-joint glove curl."""
from pathlib import Path
from mathutils import Vector as V
import bpy, sys, json, hashlib
import numpy as np
raw, fitted, dst, profile=sys.argv[-4:]
root=Path(raw)
base=root/'base.obj'
cut=np.load(Path(fitted)/'16.npz')
assert hashlib.sha256(base.read_bytes()).hexdigest()=='8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c'
src=json.loads((root/'default_weights.mhw').read_text());assert src['license']=='CC0'
bpy.ops.wm.read_factory_settings(use_empty=True)
verts=[];uvs=[];faces=[];group=''
for l in base.read_text().splitlines():
    a=l.split()
    if not a:continue
    if a[0]=='v':verts.append(V(tuple(map(float,a[1:4]))))
    if a[0]=='vt':uvs.append(tuple(map(float,a[1:3])))
    if a[0]=='g':group=a[1]
    if a[0]=='f' and group=='body':faces.append([tuple(int(v)-1 for v in x.split('/')[:2]) for x in a[1:]])
hands=set();thumb={};index={}
for key,values in src['weights'].items():
    if key.startswith(('finger','wrist')): hands.update(i for i,w in values if w>.025)
    if key.startswith('finger2-'):
        for i,w in values:index[i]=index.get(i,0)+w
    if key.startswith('finger1-'):
        for i,w in values:thumb[i]=thumb.get(i,0)+w
origin=V((4.29,2.45,1.79))
forward=V((.427,-.944,1.046)).normalized()
up=forward.cross(V((.31,-.32,-.68))).normalized()
span=up.cross(forward)
for s,label in [(-1,'Left'),(1,'Right')]:
    points=[];ids={};polys=[];uv=[];curls=[]
    for poly in faces:
        if not all(v in hands and verts[v].x>0 for v,t in poly):continue
        face=[]
        for v,t in (poly[::-1] if s>0 else poly):
            if v not in ids:
                ids[v]=len(points)
                p=verts[v]-origin
                points.append((s*p.dot(span)*.113,.061+p.dot(forward)*.099,p.dot(up)*.118))
            face.append(ids[v])
            uv.append(uvs[t]);curls.append((min(1,thumb.get(v,0)),1-min(1,index.get(v,0))))
        polys.append(face)
    mesh=bpy.data.meshes.new(label)
    mesh.from_pydata(points,[],polys);mesh.update()
    layer=mesh.uv_layers.new()
    for i,t in enumerate(uv):layer.data[i].uv=t
    weight=mesh.uv_layers.new()
    for i,w in enumerate(curls):weight.data[i].uv=w
    for f in mesh.polygons:f.use_smooth=True
    obj=bpy.data.objects.new(label,mesh);bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    if profile!='pc':
        dec=obj.modifiers.new('Palm','DECIMATE');dec.ratio=.62 if profile=='mobile' else .24
        bpy.ops.object.modifier_apply(modifier=dec.name)
    print(label, sum(len(p.vertices)-2 for p in mesh.polygons),'tris',tuple(obj.dimensions))
    # Cut the actual expedition jacket off at the elbow. Its authored
    # pattern and seam tangents survive the wrist-space change of basis.
    p,w,tri,tex=(cut['coat'+k] for k in 'pwfu')
    mask=((w[:,10 if s<0 else 12]>.16)&(p[:,1]<1.165))[tri].all(1)
    idx,order=np.unique(tri[mask].ravel(),return_inverse=True)
    points=[]
    for x,y,z in p[idx]:
        depth=y-.873
        points.append(((x-s*(.284-.071*depth))*1.26+s*.092*depth,
                       -depth,(-z-.027+.047*depth)*1.15))
    sleeve=bpy.data.meshes.new('Sleeve'+label)
    sleeve.from_pydata(points,[],order.reshape(-1,3).tolist())
    uv=tex[mask].copy()
    uv[:,:,0]=(uv[:,:,0]-.05)/.9
    sleeve.uv_layers.new().data.foreach_set('uv',np.ascontiguousarray(uv,dtype='f').ravel())
    sleeve.polygons.foreach_set('use_smooth',np.ones(len(sleeve.polygons),dtype=bool))
    sleeve.update()
    ob=bpy.data.objects.new(sleeve.name,sleeve)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob
    print(ob.name,len(sleeve.polygons))
bpy.ops.wm.save_as_mainfile(filepath=dst)
