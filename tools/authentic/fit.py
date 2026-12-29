"""Blender 5.3.1, PR46 cloud.sh run fit.py -- /scratch/stock /scratch/build AREA.
One metre per unit. Keep sliding fronts and hinge leaves independent of the carcase."""
import bpy, bmesh, sys, json, math
from pathlib import Path
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
import numpy as np
sys.path.insert(0,str(Path(__file__).parent))
# Same 4 by 4 layout as atlas.py. No image decoder in the export process.
src,dst,area=sys.argv[-3:]
src,dst,area=Path(src),Path(dst),int(area)
keys=(Path(__file__).parent/'selection.txt').read_text().splitlines()[area].split()
limits=[
 [2300,2300,1850,620,2400,960,1100,460,970,850,1120,1350,1280,2250,1350,1240],
 [2350,2200,940,1980,900,890,1400,3800,3900,2600,1300,1100,980,790,860,1150],
 [1900,2400,1750,970,1450,3200,820,860,760,1200,1620,1080,1050,1120,1350,900],
 [2800,1940,2040,1400,1900,1480,2450,860,1090,1140,1850,740,680,1020,1220,1750]]
moves={2:'drawer_01',19:'door_l',33:'door_01',48:'door3',50:'drawer_01'}
def chart(cell,n,i):
    cols=1 if n==1 else 2 if n<=4 else 3
    rows=(n+cols-1)//cols
    w,h=384//cols,384//rows
    return (cell%4*384+i%cols*w+5,cell//4*384+i//cols*h+5,w-10,h-10)
def active(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active=o
def merged(objects):
    active(objects[0])
    for o in objects:o.select_set(True)
    if len(objects)>1:bpy.ops.object.join()
    ob=objects[0]
    return ob
def simplify(ob,cap):
    active(ob)
    m=ob.data
    triangles=sum(len(p.vertices)-2 for p in m.polygons)
    if triangles>cap:
        dec=ob.modifiers.new('Silhouette','DECIMATE')
        dec.ratio=cap/triangles
        dec.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=dec.name)
    bm=bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    for edge in bm.edges:
        if edge.is_manifold and edge.calc_face_angle()>math.radians(40):edge.smooth=False
    bm.to_mesh(m)
    bm.free()
    m.update()
    if len(m.polygons)>0:
        mod=ob.modifiers.new('Area normals','WEIGHTED_NORMAL')
        mod.keep_sharp=True
        bpy.ops.object.modifier_apply(modifier=mod.name)

def bake(m,bvh,span):
    # Short AO rays against the source, before LOD reduction. Vector offset
    # in metres, a conservative bend to keep thin edges readable outdoors.
    uv=m.uv_layers.new(name='Contact',do_init=False)
    values=[]
    for v in m.vertices:
        normal=v.normal
        tangent=normal.orthogonal().normalized()
        side=normal.cross(tangent)
        start=v.co+normal*span*.003
        hits=0
        for ray in (normal,normal+tangent,normal-tangent,normal+side,normal-side):
            if bvh.ray_cast(start,ray,span*.074)[0] is not None:hits+=1
        values.append(.995-.068*hits)
    for loop in m.loops:
        uv.data[loop.index].uv=(values[loop.vertex_index],.5)
    m.uv_layers.active_index=0
    m.uv_layers[0].active_render=True

def convert(slot,k):
    idx=16*area+slot
    d=src/k
    data=json.loads((d/'model.gltf').read_text())
    # Preserve authored UVs and triangle material IDs without re-embedding the 1K inputs.
    mats=data['materials']
    data['materials']=[{'name':f'Chart_{idx}_{i}'} for i in range(len(mats))]
    for field in ('animations','images','textures','samplers'):data.pop(field,None)
    temp=d/'assembly.gltf'
    temp.write_text(json.dumps(data))
    previous=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(temp),import_pack_images=False)
    bpy.context.view_layer.update()
    new=set(bpy.data.objects)-previous
    static=[];front=[]
    for ob in sorted(new,key=lambda v:v.name):
        if ob.type!='MESH':continue
        if idx==24 and ob.name.endswith('pebbles'):continue
        if idx==25 and ob.name.endswith('dirt'):continue
        if idx==58 and not ob.name.endswith('barrel01'):continue
        if idx==12 and not ob.name.startswith('bench_vice_'):continue
        mat=ob.matrix_world.copy()
        ob.parent=None
        ob.hide_set(False);ob.hide_viewport=False;ob.hide_select=False
        ob.modifiers.clear()
        ob.data=ob.data.copy()
        m=ob.data
        m.transform(mat)
        if mat.determinant()<0:m.flip_normals()
        ob.matrix_world=Matrix.Identity(4)
        while len(m.uv_layers)>1:m.uv_layers.remove(m.uv_layers[-1])
        if not m.uv_layers:m.uv_layers.new()
        m.uv_layers[0].name='Pattern'
        uv=m.uv_layers[0].data
        materials=[int(a.name.split('_')[-1].split('.')[0]) for a in m.materials]
        # Keep glass shades, omit wafer-thin protective sheets hiding the dial.
        remove=[]
        for p in m.polygons:
            i=materials[p.material_index] if materials else 0
            if 'glass' in mats[i].get('name','').lower() and idx in (15,30,31,46,53,54):
                remove.append(p.index)
            x,y,w,h=chart(slot,len(mats),i)
            for l in p.loop_indices:
                a,b=uv[l].uv
                uv[l].uv=((x+w*min(1,max(0,a)))/1536,1-(y+h*min(1,max(0,1-b)))/1536)
        if remove:
            bm=bmesh.new();bm.from_mesh(m);bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm,geom=[bm.faces[j] for j in remove],context='FACES')
            bm.to_mesh(m);bm.free()
        # Split glTF normals duplicate vertices on chart boundaries. Weld
        # the geometric seam before decimation while preserving loop UVs.
        bm=bmesh.new();bm.from_mesh(m)
        bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000008)
        if idx==23:
            # The source includes detached spare utensils left of the cart.
            bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.x<-.685],context='VERTS')
        bm.to_mesh(m);bm.free();m.update()
        m.materials.clear()
        if len(m.polygons):
            (front if idx in moves and moves[idx] in ob.name else static).append(ob)
    assert static and (idx not in moves or front),k
    for ob in new-set(static+front):bpy.data.objects.remove(ob,do_unlink=True)
    # Reserve triangles for pots even on the lowest tier. The leaf cards
    # otherwise absorb all quadric error and the pedestal collapses.
    if idx in (24,25):
        for piece in static:
            simplify(piece,(2650 if idx==24 else 1550) if 'leaves' in piece.name else 520)
    pieces=[merged(static)]
    if front:pieces.append(merged(front))
    xyz=np.array([tuple(v.co) for o in pieces for v in o.data.vertices])
    lo,hi=xyz.min(axis=0),xyz.max(axis=0)
    shift=Matrix.Translation((-(lo[0]+hi[0])/2,-(lo[1]+hi[1])/2,-lo[2]))
    print('SIZE',idx,k,*(round(t,3) for t in hi-lo),flush=True)
    for j,ob in enumerate(pieces):
        ob.name=('Leaf' if j else 'Craft')+str(idx)
        ob.data.transform(shift)
        ob.data.update()
        # Keep the moving seam out of the bake and the door axis invariant across LODs.
        high=BVHTree.FromPolygons([v.co for v in ob.data.vertices],[list(p.vertices) for p in ob.data.polygons])
        cap=limits[area][slot]
        if front:cap=int(cap*(.28 if j else .72))
        simplify(ob,cap)
        bake(ob.data,high,max(hi-lo))
        ob.data.name=ob.name
        ob.data.calc_tangents()
        if j:print('LEAF',idx,np.round(np.array(ob.bound_box).min(axis=0),3),np.round(np.array(ob.bound_box).max(axis=0),3))
        ob['budget']=cap

bpy.ops.wm.read_factory_settings(use_empty=True)
for slot,k in enumerate(keys):convert(slot,k)
def save(tier):
    bpy.ops.wm.save_as_mainfile(filepath=str(dst/f'{area}_{tier}.blend'),compress=True)
save('mobile')
for ob in list(bpy.context.scene.objects):
    # A spiral foot and two lacquer cornices need their supports at range.
    ratio=.61 if ob.name in ('Craft33','Craft34','Craft63') else .31
    before=np.array([tuple(v.co) for v in ob.data.vertices])
    simplify(ob,max(84,int(ob['budget']*ratio)))
    after=np.array([tuple(v.co) for v in ob.data.vertices])
    lo,hi=before.min(axis=0),before.max(axis=0)
    safe=np.clip(after,lo,hi)
    fit=lo+(safe-safe.min(axis=0))*(hi-lo)/np.maximum(.00001,np.ptp(safe,axis=0))
    ob.data.vertices.foreach_set('co',np.ascontiguousarray(fit,dtype='f').ravel())
    ob.data.update()
save('mobile_far')
