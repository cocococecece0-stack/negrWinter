"""Blender 5.3.1. Keep the local axes, footprint and UV islands of coast_rocks_03.
Pass a scratch file after --, then run rim_lod.gd against that file.
No images or original .blend files are written.
"""
import hashlib
import struct
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

src = Path(__file__).resolve().parents[2] / 'assets/scans/coast_rocks_03.glb'
sha = hashlib.sha256(src.read_bytes()).hexdigest()
assert sha == '1408609ce1a95279e98c2d6b8bdd6faaa672d86d1281516d636259a21b6555f6'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(src))
obj = max((o for o in bpy.context.scene.objects if o.type == 'MESH'),
          key=lambda o: len(o.data.polygons))
bpy.context.view_layer.objects.active = obj
mesh = obj.data


def bounds():
    return [Vector(op(v.co[i] for v in mesh.vertices) for i in range(3)) for op in (min, max)]


lo, hi = bounds()
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.0001)
bm.to_mesh(mesh)
bm.free()
dec = obj.modifiers.new('Foreland', 'DECIMATE')
dec.ratio = 218 / len(mesh.polygons)
dec.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier=dec.name)
mesh = obj.data
a, b = bounds()
for v in mesh.vertices:
    for j in range(3):
        v.co[j] = lo[j] + (hi[j]-lo[j]) * (v.co[j]-a[j]) / (b[j]-a[j])
mesh.update()
mesh.calc_loop_triangles()
uv = mesh.uv_layers.active.data
with open(sys.argv[sys.argv.index('--')+1], 'wb') as out:
    out.write(bytes.fromhex(sha))
    for tri in mesh.loop_triangles:
        assert tri.area > 1e-8
        for loop in reversed(tri.loops):
            v = mesh.vertices[mesh.loops[loop].vertex_index]
            p, n = v.co, v.normal.normalized()
            out.write(struct.pack('<8f', p.x, p.z, -p.y, n.x, n.z, -n.y, uv[loop].uv.x, 1-uv[loop].uv.y))
print('RIM_LOD', len(mesh.loop_triangles), lo, hi)
