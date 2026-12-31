"""Blender CPU conversion. Only 3 untextured meshes, no USD physics or scripts."""
import bpy, bmesh, math, sys, hashlib, json
from mathutils import Vector
from pathlib import Path

src, root = map(Path, sys.argv[sys.argv.index('--')+1:])
rev = "c87614185fef57102b9c9dc1d44b5fa7a2a5d844"
targets = [
    ("cleaning_bucket_iron_a01","Pail",2,1480,252,"a70407a7d910f43da72f0ede52e7b76fa5c3bdfe4b616bbc2a410ca3c064b473"),
    ("crate_plywood_a04","Plywood",5,1780,338,"178742dad1c227c587b486f56e198dfc8fcba5b9dcdb6bf2a586a6a0e31928e7"),
    ("container_bottle_clay_a01","Clay",5,924,184,"bfd5bc004170b7e2b27dfdb6ee37b6abcb92a06b5fa3d34d878db167faef1f41")]
bpy.ops.wm.read_factory_settings(use_empty=True)
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
items = []
for key,name,slot,near,far,fingerprint in targets:
    base = src/key
    source = base/'geometries.usd'
    url = f'https://huggingface.co/datasets/nvidia/simready-assets/resolve/{rev}/{key}/'
    license_file = base/'LICENSE.txt'
    assert sha(license_file)=='9ba9550ad48438d0836ddab3da480b3b69ffa0aac7b7878b5a0039e7ab429411'
    assert sha(source)==fingerprint
    scene = (base/'base.usda').read_text()
    assert 'metersPerUnit = 1' in scene and 'upAxis = "Z"' in scene
    info = dict(asset_id=key,author="NVIDIA",revision=rev,license="CC BY 4.0",url=url+"simready_usd/payloads/geometries.usd",
                license_url=url+".metadata/LICENSE.txt",license_sha256=sha(license_file),sha256=fingerprint,
                units_url=url+"simready_usd/payloads/base.usda",units_sha256=sha(base/"base.usda"),
                blender=bpy.app.version_string,slot=slot,meshes={})
    items.append(info)
    before = set(bpy.data.objects)
    bpy.ops.wm.usd_import(filepath=str(source), import_materials=False, import_cameras=False, import_lights=False)
    new = set(bpy.data.objects)-before
    obj, = [o for o in new if o.type=="MESH"]
    raw = obj.data.copy()
    raw.transform(obj.matrix_world)
    for o in new: bpy.data.objects.remove(o,do_unlink=True)
    while raw.uv_layers: raw.uv_layers.remove(raw.uv_layers[0])
    for suffix,target in [("",near),("Far",far)]:
        mesh = raw.copy()
        part = bpy.data.objects.new(name+suffix,mesh)
        bpy.context.collection.objects.link(part)
        bpy.context.view_layer.objects.active = part
        mesh.calc_loop_triangles()
        mod = part.modifiers.new("Silhouette","DECIMATE")
        mod.ratio = min(1.,target/len(mesh.loop_triangles))
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm,faces=bm.faces[:])
        bmesh.ops.dissolve_degenerate(bm,dist=.00001,edges=bm.edges[:])
        bmesh.ops.triangulate(bm,faces=bm.faces[:])
        bm.normal_update()
        bb = list(zip(*(v.co for v in bm.verts)))
        pivot = Vector([(min(c)+max(c))*.5 for c in bb[:2]]+[min(bb[2])])
        for v in bm.verts: v.co -= pivot
        for e in bm.edges: e.smooth = e.is_manifold and e.calc_face_angle(0)<math.radians(38)
        uv = bm.loops.layers.uv.new("Metres")
        finish = bm.loops.layers.uv.new("Finish")
        for f in bm.faces:
            f.smooth = True
            f.material_index=0
            a = max(range(3),key=lambda i:abs(f.normal[i]))
            for loop in f.loops:
                u,v = [n for i,n in enumerate(loop.vert.co) if i!=a]
                if (f.normal[a]<0)!=(a==1): u=-u
                loop[uv].uv = (u/2,v/2)
                loop[finish].uv = ((slot+.5)/8,.04)
        bm.to_mesh(mesh)
        bm.free()
        mod = part.modifiers.new("Creases","WEIGHTED_NORMAL")
        mod.keep_sharp = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        info["meshes"][part.name] = dict(triangles=len(mesh.polygons),xyz_m=[round(max(bb[i])-min(bb[i]),4) for i in (0,2,1)])
out = root/"assets/props/world_detail_v4/v4_supply.glb"
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_materials='NONE',export_yup=True,
                          export_animations=False,export_texcoords=True,export_tangents=True)
manifest = dict(assets=items,file=str(out.relative_to(root)),output_sha256=sha(out),bytes=out.stat().st_size)
(root/'docs/handoff/wave4/world/SimReady.json').write_text(json.dumps(manifest,indent=2)+'\n')
