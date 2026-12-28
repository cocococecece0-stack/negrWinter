"""Blender 5.3.1. Inspect the shipped files including their authored LODs; no rendering."""
import sys
import json
import math
from pathlib import Path
import bpy

root = Path(__file__).resolve().parents[2] / "assets"
out = Path(sys.argv[sys.argv.index("--")+1])
assert bpy.app.version == (5,3,1)
data = {}
for folder in ("noctis","xinhai_world","morozov_v3","environment","two_city_v5"):
    for file in sorted((root/folder).glob("*.glb")):
        if folder=="environment" and not file.name.startswith("silver_fir"): continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(file),import_shading="NORMALS")
        records = {}
        for ob in bpy.context.scene.objects:
            if ob.type!="MESH": continue
            mesh = ob.data
            mesh.calc_loop_triangles()
            coords = [ob.matrix_world @ v.co for v in mesh.vertices]
            # Blender X,-Z,Y to the Y-up frame used at the Godot socket.
            axes = list(zip(*[(v.x,v.z,-v.y) for v in coords]))
            uv = mesh.uv_layers[0].data if mesh.uv_layers else None
            zero = flat = inverted = 0
            for tri in mesh.loop_triangles:
                if tri.area < 1e-10: zero += 1
                if uv:
                    a,b,c = (uv[i].uv for i in tri.loops)
                    if abs((b-a).cross(c-a)) < 1e-11: flat += 1
                if sum(mesh.corner_normals[i].vector.dot(tri.normal) for i in tri.loops)<0:
                    inverted += 1
            assert all(math.isfinite(a) for axis in axes for a in axis)
            assert all(math.isfinite(a) for layer in mesh.uv_layers for item in layer.data for a in item.uv)
            records[ob.name] = dict(bounds=[[round(min(a),5),round(max(a),5)] for a in axes],
                triangles=len(mesh.loop_triangles),uv=len(mesh.uv_layers),
                zero_area=zero,flat_uv=flat,reversed=inverted)
        assert records, file
        data[str(file.relative_to(root))] = records
        out.write_text(json.dumps(data,indent=2))
print("INSPECTED",len(data),"files",sum(map(len,data.values())),"mesh objects")
