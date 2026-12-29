"""Rebuild an inspection tray from the four licensed glTF 1K inputs. Never vendor originals."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys

MODELS = {"croissant":"Pastry","binder_notebook":"Ledger","vintage_hand_drill":"Drill","seadogs_compass":"Compass"}
OUT = Path(__file__).resolve().parents[2]/"assets/interior_world"


def fetch(root):
    original = json.loads((OUT/"SOURCES.json").read_text())
    catalog = json.loads((root/"models.json").read_text())
    for key in MODELS:
        src = json.loads((root/(key+".files")).read_text())["gltf"]["1k"]["gltf"]
        files = {}
        for name, source in {key+".gltf":src, **src["include"]}.items():
            path = root/key/name
            assert path.resolve().is_relative_to((root/key).resolve())
            url = source["url"]
            assert url.startswith("https://dl.polyhaven.org/file/ph-assets/")
            path.parent.mkdir(exist_ok=True,parents=True)
            if not path.exists():
                subprocess.run(["curl","-fLsS",url,"-o",str(path)],check=True)
            data = path.read_bytes()
            assert hashlib.md5(data).hexdigest()==source["md5"]
            files[name] = dict(url=url,sha256=hashlib.sha256(data).hexdigest())
        original[key] = dict(page="https://polyhaven.com/a/"+key,authors=catalog[key]["authors"],
                             version="glTF 1K",files_hash=catalog[key].get("files_hash"),spdx="CC0-1.0",
                             license="https://polyhaven.com/license",inputs=files)
    for key in ["gothic_coffee_table","book_encyclopedia_set_01"]:
        doc = json.loads((OUT.parent/"noctis/SOURCES.json").read_text())["assets"][key]
        original[key] = dict(doc,authors=catalog[key]["authors"],spdx="CC0-1.0",
                             license="https://polyhaven.com/license")
    for key in ["chinese_tea_table","wooden_crate_02"]:
        original.pop(key,None)
    (OUT/"SOURCES.json").write_text(json.dumps(original,indent=2,ensure_ascii=False)+"\n")
    for channel in ["diff","nor_gl","arm"]:
        args = ["montage"]
        for name in MODELS:
            path = root/name/"textures"/f"{name}_{channel}_1k.jpg"
            args += ["(",str(path),"-resize","504x504!","-virtual-pixel","edge","-set",
                     "option:distort:viewport","512x512-4-4","-distort","SRT","0","+repage",")"]
        subprocess.run(args+["-tile","2x2","-geometry","+0+0","-sampling-factor","4:4:4",
                            "-quality","95",str(OUT/("tray_"+channel+".jpg"))],check=True)
        imp = OUT/("tray_"+channel+".jpg.import")
        if not imp.exists():
            params = (OUT/(channel+".jpg.import")).read_text().split("[params]")[1]
            imp.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]'+params)


def build(root):
    import bpy
    import bmesh
    from mathutils import Matrix,Vector
    from math import radians
    for tier in ["mobile","pc","mobile_far"]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.preferences.filepaths.save_version = 0
        scene = bpy.context.scene
        scene.unit_settings.system = 'METRIC'
        low = bpy.data.collections.new("LOW")
        scene.collection.children.link(low)
        mat = bpy.data.materials.new("Tray")
        for slot,(key,title) in enumerate(MODELS.items()):
            bpy.ops.import_scene.gltf(filepath=str(root/key/(key+".gltf")),import_pack_images=False)
            imported = list(bpy.context.selected_objects)
            combined = bmesh.new()
            for ob in imported:
                if ob.type!="MESH" or ob.name.endswith("_closed"): continue
                mesh = ob.data.copy()
                pose = ob.matrix_world.copy()
                if title=="Drill": pose = Matrix.Rotation(radians(90),4,'Y') @ pose
                mesh.transform(pose)
                combined.from_mesh(mesh)
            for ob in imported: bpy.data.objects.remove(ob,do_unlink=True)
            bmesh.ops.remove_doubles(combined,verts=list(combined.verts),dist=.000006)
            bmesh.ops.dissolve_degenerate(combined,edges=list(combined.edges),dist=.000001)
            mesh = bpy.data.meshes.new(title)
            combined.to_mesh(mesh)
            combined.free()
            mesh.update()
            mesh.materials.append(mat)
            for face in mesh.polygons: face.material_index = 0
            ob = bpy.data.objects.new(title,mesh)
            low.objects.link(ob)
            bpy.context.view_layer.objects.active = ob
            limit = {"mobile":2350,"pc":5460,"mobile_far":303}[tier]
            if len(mesh.loop_triangles)>limit:
                mod = ob.modifiers.new("Screen size","DECIMATE")
                mod.ratio = limit/len(mesh.loop_triangles)
                mod.use_collapse_triangulate = True
                bpy.ops.object.modifier_apply(modifier=mod.name)
            mesh = ob.data
            # The open binder shares a central seam across page leaves.
            # Separate leaves, give them paper thickness and drop collapsed wires.
            clean = bmesh.new()
            clean.from_mesh(mesh)
            bmesh.ops.remove_doubles(clean,verts=list(clean.verts),dist=.000101)
            bmesh.ops.delete(clean,geom=[e for e in clean.edges if e.is_wire],context="EDGES")
            bmesh.ops.delete(clean,geom=[v for v in clean.verts if not v.link_faces],context="VERTS")
            seams = [e for e in clean.edges if len(e.link_faces)>2]
            if seams:
                bmesh.ops.split_edges(clean,edges=seams)
                clean.normal_update()
                for _ in range(5):
                    leaves = bmesh.ops.find_doubles(clean,verts=list(clean.verts),dist=.00011)["targetmap"]
                    if not leaves: break
                    for v in leaves:
                        v.co += v.normal*.00016
            clean.to_mesh(mesh)
            clean.free()
            mesh.update()
            for pt in mesh.uv_layers.active.data:
                u,v = pt.uv
                pt.uv = (slot%2*.5+(4+504*u)/1024.,(1-slot//2)*.5+(4+504*v)/1024.)
            verts = [v.co for v in mesh.vertices]
            lo = Vector(min(p[i] for p in verts) for i in range(3))
            hi = Vector(max(p[i] for p in verts) for i in range(3))
            pivot = (lo+hi)*.5
            pivot.z = lo.z
            mesh.transform(Matrix.Translation(-pivot))
            mesh.set_sharp_from_angle(angle=radians(38))
            for face in mesh.polygons: face.use_smooth = True
            if title!="Pastry":
                weights = ob.modifiers.new("Machined edges","WEIGHTED_NORMAL")
                weights.keep_sharp = True
                bpy.ops.object.modifier_apply(modifier=weights.name)
            print("TRAY",tier,title,tuple(hi-lo),len(ob.data.loop_triangles))
        bpy.ops.wm.save_as_mainfile(filepath=str(root/("tray_"+tier+".blend")))


if "--" in sys.argv:
    build(Path(sys.argv[-1]))
else:
    fetch(Path(sys.argv[1]))
