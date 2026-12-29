"""Blender 4.3.2 -b -t 2 -P coupe.py -- OUT. Input is the verified sample from source.py."""
import bpy, bmesh, json, sys
from pathlib import Path
from collections import defaultdict
from mathutils import Vector

out = Path(sys.argv[sys.argv.index("--")+1]).resolve()
out.mkdir(parents=True, exist_ok=True)
records = json.load(open("sample-geometry.json"))
bpy.ops.wm.read_factory_settings(use_empty=True)
# Connected components on the original welded surface, before decimation.
# A badge can span multiple hard-normal and UV seams.
def islands(section):
    first = {}
    roots = []
    for i,v in enumerate(section["points"]):
        roots.append(first.setdefault(tuple(round(c,4) for c in v),i))

    def root(i):
        while roots[i] != i:
            i = roots[i]
        return i
    ids=section["indices"]
    for i in range(0,len(ids),3):
        for j in ids[i+1:i+3]:
            roots[root(j)]=root(ids[i])
    return [root(i) for i in range(len(roots))]

# Licence plate graphics, inner/outer duplicated glass and repeated axles
# are intentionally not carried into the export. The right and left wheels
# are instanced twice at runtime.
names={0:"Coach",1:"Plate",2:"Trim",3:"RimL",4:"RimR",10:"Panes",11:"Beam",
       12:"Tail",13:"Beam",14:"InnerL",15:"LeafL",17:"LightL",
       20:"LeafR",21:"InnerR",25:"LightR"}
components = defaultdict(list)
for k,name in names.items():
    obj=records[k]
    groups=islands(obj)
    points=obj["points"]
    ids=obj["indices"]
    for i in range(0,len(ids),3):
        verts=ids[i:i+3]
        part=groups[verts[0]]
        label=name
        if k==2:
            # Front three-point star, rear emblem + backing, steering emblem.
            if part in (13475,10189,6014,18768): continue
            if part in (18820,14158,13505,20951):
                label="Steer"
        if k in (3,4):
            # Omit the raised hub star. The separate circular disc stays.
            if all(abs(points[j][0]-1.546)<.029 and abs(points[j][2]-.3437)<.029
                   and abs(points[j][1])>.866 for j in verts):
                continue
        components[label].append((k,i))
offsets={"RimL":(1.546,.8019,.3437),"RimR":(1.546,-.7966,.3437),
         "Steer":(.422,.372,.925)}
# Source X points forward. glTF/Godot forward is -Z. Keep the GT's swept
# 4.5 x 2.15 m envelope and original road contact after suspension heave.
def xyz(p,name):
    x,y,z=Vector(p)-Vector(offsets.get(name,(0,0,0)))
    return (-y*1.018,x*.954,z*.954+(.008 if name not in offsets else 0))

def section(name,faces):
    coords,polys,uv,normals=[],[],[],[]
    lookup={}
    for k,i in faces:
        m=records[k]
        tri=[]
        for n in range(i,i+3):
            v=m["indices"][n]
            key=(k,v)
            if key not in lookup:
                lookup[key]=len(coords)
                coords.append(xyz(m["points"][v],name))
            tri.append(lookup[key])
            uv.append(m["uv"][n if m["uv_mode"]=="faceVarying" else v])
            x,y,z=m["normals"][n if m["n_mode"]=="faceVarying" else v]
            normals.append(Vector((-y/1.018,x/.954,z/.954)).normalized())
        polys.append(tri)
    me=bpy.data.meshes.new(name)
    me.from_pydata(coords,[],polys)
    me.update()
    layer=me.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv",[c for t in uv for c in t])
    for f in me.polygons: f.use_smooth=True
    me.normals_split_custom_set(normals)
    obj=bpy.data.objects.new(name,me)
    bpy.context.collection.objects.link(obj)
    # Remove exporter splits before reduction while retaining per-loop UVs.
    bm=bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000005)
    bmesh.ops.dissolve_degenerate(bm,edges=list(bm.edges),dist=.000003)
    for edge in bm.edges:
        if edge.is_manifold and edge.calc_face_angle()>.70: edge.smooth=False
    bm.to_mesh(me)
    bm.free()
    me.update()
    return obj

keep={"Coach":.295,"Trim":.30,"RimL":.18,"RimR":.18,"Steer":.64,"Panes":.24,
      "LeafL":.38,"LeafR":.38,"InnerL":.32,"InnerR":.32,"Beam":.7,"Tail":.7}
for version in ("mobile","pc","far"):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for name,faces in components.items():
        if version=="far" and name in ("Trim","Steer","InnerR","InnerL","Plate"): continue
        obj=section(name,faces)
        ratio=keep.get(name,.69)
        if version=="pc": ratio=min(1.,ratio*2.48)
        if version=="far": ratio=.048 if name=="Coach" else (.032 if name.startswith("Rim") else .09)
        bpy.context.view_layer.objects.active=obj
        if ratio<1:
            mod=obj.modifiers.new("Silhouette","DECIMATE")
            mod.ratio=ratio
            mod.use_collapse_triangulate=True
            bpy.ops.object.modifier_apply(modifier=mod.name)
        mesh=obj.data
        mesh.calc_loop_triangles()
        assert len(mesh.loop_triangles)>0 and mesh.uv_layers.active
        print("DETAIL",version,name,len(mesh.loop_triangles))
    bpy.ops.export_scene.gltf(filepath=str(out/(version+".glb")),export_format="GLB",
        export_normals=True,export_tangents=True,export_texcoords=True,export_materials="NONE",
        export_animations=False,export_cameras=False,export_lights=False)
