"""Export a local licensed authored model; no network or untrusted auto-run."""
import argparse,json,sys
from pathlib import Path
import bpy
args=argparse.ArgumentParser()
args.add_argument("source",type=Path);args.add_argument("output",type=Path)
args.add_argument("--profile",choices=("mobile","mobile_far","pc"),default="mobile")
args.add_argument("--ratio",type=float,default=None,help="Override static mesh decimation, 0 < ratio <= 1")
a=args.parse_args(sys.argv[sys.argv.index("--")+1:])
p=json.loads((Path(__file__).parent/"profiles.json").read_text())[a.profile]
ratio=p["static_ratio"] if a.ratio is None else a.ratio
assert 0 < ratio <= 1, "invalid ratio"
source=a.source.resolve(strict=True);out=a.output.resolve()
assert out.suffix.lower()==".glb" and out!=source, "output must be a separate GLB"
out.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
ext=source.suffix.lower()
if ext==".blend": bpy.ops.wm.open_mainfile(filepath=str(source),use_scripts=False)
elif ext in (".glb",".gltf"): bpy.ops.import_scene.gltf(filepath=str(source))
elif ext==".fbx": bpy.ops.import_scene.fbx(filepath=str(source))
elif ext==".obj": bpy.ops.wm.obj_import(filepath=str(source))
else: raise SystemExit("Unsupported local input format")
def tri(obj):
    obj.data.calc_loop_triangles();return len(obj.data.loop_triangles)
meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
assert meshes,"no model geometry"
before=sum(tri(o) for o in meshes)
changed=[]
for o in meshes:
    # Keep collision proxies, morphs, skinning, existing vertex groups and animation intact.
    if ratio==1 or tri(o)<p["decimate_above_triangles"] or o.data.shape_keys or o.vertex_groups or o.animation_data or any(m.type=="ARMATURE" for m in o.modifiers) or any(s in o.name.lower() for s in ("-col","_col","collision")):continue
    if o.data.users>1:o.data=o.data.copy()
    bpy.ops.object.select_all(action="DESELECT");o.hide_set(False);o.select_set(True);bpy.context.view_layer.objects.active=o
    n=tri(o)
    mod=o.modifiers.new("Export-only budget","DECIMATE");mod.ratio=ratio
    bpy.ops.object.modifier_apply(modifier=mod.name)
    changed.append({"mesh":o.name,"before":n,"after":tri(o)})
# Embedded raster images get a maximum pixel dimension. Preserve aspect and colour space.
resized=[]
for image in bpy.data.images:
    if image.source!="FILE" and image.source!="GENERATED":continue
    w,h=image.size
    if max(w,h)>p["max_texture"]:
        factor=p["max_texture"]/max(w,h)
        image.scale(max(1,round(w*factor)),max(1,round(h*factor)))
        if image.source=="FILE":
            # Give resized pixels a unique embedded PNG, never rewrite input assets.
            image.file_format="PNG"
            image.pack()
        resized.append({"image":image.name,"from":[w,h],"to":list(image.size)})
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.context.scene.objects:
    if o.type in {"MESH","ARMATURE","EMPTY","CURVE"}:
        o.hide_set(False);o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",use_selection=True,export_animations=True,export_skins=True,export_yup=True)
after=sum(tri(o) for o in meshes)
report={"profile":a.profile,"source":source.name,"file":out.name,"static_ratio":ratio,"mesh_count":len(meshes),"triangles_before":before,"triangles_after":after,"decimated":changed,"resized":resized,"bytes":out.stat().st_size}
out.with_suffix(".json").write_text(json.dumps(report,indent=2)+"\n")
print("GLB_EXPORT_PASS",json.dumps(report))
