"""Original folded window/portal extrusion. Blender metres, Y negative faces street.
Each continuous mitred strip has a UV finish ID read by Parts.surround.
No materials, lights, shading helpers or physics exported.
"""
from pathlib import Path
import sys
import bpy

out = Path(sys.argv[sys.argv.index("--")+1]).resolve()
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
verts, faces, finishes = [], [], []
# Flange, chamfered bead, rolled lip, weather groove, inner reveal,
# insulating gasket. Back is open against the host wall.
profile = [
    (0, -.024, 0),
    (0, .182, 0),
    (.038, .222, 1),
    (.128, .222, 0),
    (.142, .197, 1),
    (.149, .158, 2),
    (.166, .158, 2),
    (.178, .181, 1),
    (.205, .181, 0),
    (.235, .069, 0),
    (.235, .018, 2),
]
for inset, depth, code in profile:
    start = len(verts)
    for x, z in ((-1,-1),(1,-1),(1,1),(-1,1)):
        verts.append((x*(1.36-inset), -depth, z*(1.12-inset)))
    if start:
        for i in range(4):
            j = (i+1) % 4
            faces.append((start-4+i, start-4+j, start+j, start+i))
            finishes.append(code)

mesh = bpy.data.meshes.new("FoldedReveal")
mesh.from_pydata(verts, [], faces)
mesh.update()
assert not mesh.validate()
uv = mesh.uv_layers.new(name="Finish")
for face, code in zip(mesh.polygons, finishes):
    for loop, vertex in zip(face.loop_indices, face.vertices):
        x, y, z = verts[vertex]
        uv.data[loop].uv = (code+.5+x*.1, z*.35+.5)
obj = bpy.data.objects.new(mesh.name, mesh)
bpy.context.collection.objects.link(obj)
bpy.ops.wm.save_as_mainfile(filepath=str(out / "surround.blend"))
