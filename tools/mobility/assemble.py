"""Run in Blender via cloud.sh run assemble.py -- SCRATCH OUT. No live source dependencies."""
import sys
import bpy
import bmesh
import numpy as np
from pathlib import Path
from collections import defaultdict

tmp,out=map(Path,sys.argv[sys.argv.index('--')+1:])
bpy.ops.wm.read_factory_settings(use_empty=True)

def section(name,rows):
    coords,indices,uv,parts=[],[],[],[]
    axle=.125 if name.startswith('Front') else .875 if name.startswith('Rear') else .5
    count=0
    for xyz,f,st,kind in rows:
        unique,idx=np.unique(f,return_inverse=True)
        coords.append(xyz[unique])
        indices.append(idx.reshape(-1,3)+count)
        count+=len(unique)
        uv.append(st)
        parts.append(np.tile([(kind+.5)/20,1-axle],(f.size,1)))
    me=bpy.data.meshes.new(name)
    me.from_pydata(np.concatenate(coords).tolist(),[],np.concatenate(indices).tolist())
    me.update()
    layer=me.uv_layers.new(name='UVMap')
    layer.data.foreach_set('uv',np.concatenate(uv).astype('f').ravel())
    if name in ['Hull','FrontL','FrontR','RearL','RearR']:
        me.uv_layers.new(name='Finish').data.foreach_set('uv',np.concatenate(parts).astype('f').ravel())
    bm=bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000005)
    bmesh.ops.dissolve_degenerate(bm,edges=list(bm.edges),dist=.000003)
    for face in bm.faces: face.smooth=True
    for e in bm.edges:
        if e.is_manifold and e.calc_face_angle()>.70: e.smooth=False
    bm.to_mesh(me)
    bm.free()
    me.update()
    return me

def bounds(me):
    a=np.empty(len(me.vertices)*3,'f')
    me.vertices.foreach_get('co',a)
    a=a.reshape(-1,3)
    return a,a.min(0),a.max(0)

def reduce(name,me,budget):
    ob=bpy.data.objects.new(name,me.copy())
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob
    if budget<len(me.polygons):
        mod=ob.modifiers.new('Silhouette','DECIMATE')
        mod.ratio=max(.005,budget/len(me.polygons))
        mod.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        # Independent axle and hinge reductions, with fixed contact planes.
        _,lo,hi=bounds(me)
        v,a,b=bounds(ob.data)
        v[:]=(v-a)*(hi-lo)/np.maximum(b-a,1e-6)+lo
        ob.data.vertices.foreach_set('co',v.ravel())
        ob.data.update()
    ob.data.validate(clean_customdata=False)
    ob.data.update()
    normal=ob.modifiers.new('Panel normals','WEIGHTED_NORMAL')
    normal.keep_sharp=True
    normal.weight=30
    bpy.ops.object.modifier_apply(modifier=normal.name)
    return ob

def sliding_leaf(ob):
    # Split the actual offside entrance on the donor, after simplification.
    # UV2.y=.38 is a door, .5 fixed coachwork. Keep UV0 continuous.
    bm=bmesh.new()
    bm.from_mesh(ob.data)
    for axis,cut in [(1,.81),(1,2.15),(2,.724),(2,3.69),(0,1.34)]:
        n=[0.,0.,0.]
        n[axis]=1.
        q=[x*cut for x in n]
        faces=[f for f in bm.faces if any(v.co.x>1.27 for v in f.verts)
               and min(v.co[axis] for v in f.verts)<cut<max(v.co[axis] for v in f.verts)]
        geom=set(faces)
        for f in faces: geom.update(f.edges);geom.update(f.verts)
        bmesh.ops.bisect_plane(bm,geom=list(geom),dist=.00001,plane_co=q,plane_no=n)
    layer=bm.loops.layers.uv['Finish']
    count=0
    for face in bm.faces:
        x,y,z=face.calc_center_median()
        if x>1.34 and .81<y<2.15 and .724<z<3.69:
            for loop in face.loops: loop[layer].uv.y=.62
            count+=1
    assert count>10
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.validate()
    ob.data.update()

for source in sorted(tmp.glob('*.npz')):
    groups=defaultdict(list)
    with np.load(source) as data:
        for i in (x for x in data if x.isdigit()):
            name,kind=data[i]
            groups[str(name)].append((data['p'+i],data['f'+i],data['u'+i],int(kind)))
    road='Hull' in groups
    prefix=out/'street'/source.stem if road else out/source.stem
    prefix.mkdir(exist_ok=True,parents=True)
    meshes={name:section(name,rows) for name,rows in groups.items()}
    tiers=[('mobile',1.),('pc',2.45),('far',.144)]
    if source.stem=='coach': tiers.append(('boarding',7.))
    for tier,mult in tiers:
        objects=[]
        for name,me in meshes.items():
            if road:
                budget=(4900 if name=='Hull' else 430)*mult
                if name=="Hull" and tier=="far" and source.stem in ["taxi","coach"]: budget=2350
            else:
                budget={'Trim':10100,'Coach':7600,'Steer':1470,'Panes':1600}.get(name,
                    2120 if name.startswith('Rim') else 1280 if name.startswith(('Inner','Leaf')) else 480)*mult
            ob=reduce(name,me,max(budget,36))
            if name=='Hull' and source.stem=='coach' and tier!='far': sliding_leaf(ob)
            objects.append(ob)
        if road:
            for ob in objects: ob.select_set(True)
            bpy.context.view_layer.objects.active=objects[0]
            bpy.ops.object.join()
            objects=[bpy.context.active_object]
            objects[0].name='Street'
        for ob in objects: assert not ob.data.validate(clean_customdata=False)
        print('FLEET',source.stem,tier,sum(len(ob.data.polygons) for ob in objects),flush=True)
        bpy.ops.export_scene.gltf(filepath=str(prefix/(tier+'.glb')),export_format='GLB',
            export_materials='NONE',export_normals=True,export_tangents=True,
            export_texcoords=True,export_animations=False,export_cameras=False,export_lights=False)
        for ob in objects: bpy.data.objects.remove(ob,do_unlink=True)
    bpy.data.orphans_purge(do_recursive=True)
