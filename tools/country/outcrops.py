"""Rebuild the country survey GLBs in Blender 4.3+
blender -b -t 2 --factory-startup --python-exit-code 1 -P tools/country/outcrops.py -- /path/to/scans
The directory contains <id>/<id>.gltf and <id>/<id>.bin verified in provenance.json.
Textures are bound at runtime. Preserve the authored island UVs at every LOD.
"""
from pathlib import Path
import sys, json, hashlib
import bpy, bmesh
from mathutils import Matrix, Vector
from math import radians
src = Path(sys.argv[sys.argv.index("--")+1])
dest = Path(__file__).resolve().parents[2]/"assets/country/field"
dest.mkdir(exist_ok=True)
source={entry["id"]:entry for entry in json.loads((dest.parent/"provenance.json").read_text())["scans"]}
for scan,targets in [
    ("rock_moss_set_01",[(1,"erratic",284),(4,"shard",186)]),
    ("tree_stump_01",[(0,"snag",444)]),
    ("grass_medium_01",[(11,"bent",70),(4,"rush",163)]),
    ("fern_02",[(2,"bracken",360)]),
    ("namaqualand_cliff_02",[(0,"tor",1090),(0,"tor_far",126)]),
]:
    if "--tor" in sys.argv and scan!="namaqualand_cliff_02": continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path=src/scan/(scan+".gltf")
    for part in (path,path.with_suffix(".bin")):
        assert hashlib.sha256(part.read_bytes()).hexdigest()==source[scan]["files"][part.name]["sha256"]
    # Strip the material graph before import. Shared texture data lives in Godot.
    data=json.loads(path.read_bytes())
    for m in data['meshes']:
        for p in m['primitives']:p.pop('material',None)
    for key in ['images','textures','materials','samplers']:data.pop(key,None)
    bare=path.with_name('mesh.gltf')
    bare.write_text(json.dumps(data))
    bpy.ops.import_scene.gltf(filepath=str(bare))
    bpy.ops.object.select_all(action='DESELECT')
    for index,name,budget in targets:
        donor=bpy.data.objects[data["nodes"][index]["name"]]
        obj=donor.copy()
        obj.data=donor.data.copy()
        obj.name=name
        bpy.context.collection.objects.link(obj)
        obj.select_set(True)
        bpy.context.view_layer.objects.active=obj
        # Keep the original metre scale. A common local origin for both cliff LODs.
        obj.data.transform(obj.matrix_world)
        obj.matrix_world=Matrix.Identity(4)
        v=obj.data.vertices
        low=Vector(min(a.co[j] for a in v) for j in range(3))
        high=Vector(max(a.co[j] for a in v) for j in range(3))
        center=(low+high)*.5
        center.z=low.z
        obj.data.transform(Matrix.Translation(-center))
        leaf=name in ('rush','bent','bracken')
        if not leaf:
            bm=bmesh.new()
            bm.from_mesh(obj.data)
            bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.00005)
            bm.to_mesh(obj.data)
            bm.free()
        obj.data.calc_loop_triangles()
        original=len(obj.data.loop_triangles)
        if original>budget:
            mod=obj.modifiers.new("Silhouette","DECIMATE")
            mod.ratio=budget/original
            mod.use_collapse_triangulate=True
            bpy.ops.object.modifier_apply(modifier=mod.name)
        mesh=obj.data
        if name in ("tor","tor_far"):
            # This is an *open*, obliquely scanned face. Roll the outer
            # rim behind the bedding plane instead of exposing cut edges.
            # Use the same physical datum at both levels. Interior UVs stay
            # in the scan's chart, even on disconnected texture islands.
            bm=bmesh.new()
            bm.from_mesh(mesh)
            normal=Vector((0,-1,1)).normalized()
            edge={v for e in bm.edges if e.is_boundary for v in e.verts}
            for point in bm.verts:
                depth=point.co.dot(normal)
                tangent=point.co-normal*depth
                if point in edge:
                    depth=min(depth,.36)
                else:
                    depth=2.42+1.37*(depth-2.42)
                point.co=tangent+normal*depth
            bm.normal_update()
            bm.to_mesh(mesh)
            bm.free()
        if not leaf:
            mesh.shade_smooth()
            mesh.set_sharp_from_angle(angle=radians(42))
        mesh.calc_loop_triangles()
        assert mesh.uv_layers.active
        print("LOD",name,original,len(mesh.loop_triangles),tuple(round(d,3) for d in obj.dimensions))
        bpy.ops.export_scene.gltf(filepath=str(dest/(name+".glb")),export_format="GLB",
            use_selection=True,export_tangents=True,export_materials='NONE',
            export_vertex_color='NONE',export_yup=True)
        obj.select_set(False)
        bpy.data.objects.remove(obj,do_unlink=True)
