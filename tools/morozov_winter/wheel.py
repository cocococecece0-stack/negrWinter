"""Morozov, original 16 inch-style cast split spokes. Axle faces +X.
Model units precede the parked vehicle's 0.88 uniform scale.
Run headless with -- /absolute/path/to/output_dir
"""
from math import sin, cos, tau
from pathlib import Path
import sys
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--')+1]).resolve()
out.mkdir(parents=True,exist_ok=True)
verts, faces, codes = [], [], []

def polar(x, r, a):
    verts.append((x, r*cos(a), r*sin(a)))
    return len(verts)-1

def face(code, *indices):
    faces.append(indices)
    codes.append(code)

def turn(profile, n, code, cap=False):
    prev = None
    for x, radius in profile:
        loop = [polar(x, radius, tau*i/n) for i in range(n)]
        if prev:
            for i in range(n):
                face(code, prev[i-1], prev[i], loop[i], loop[i-1])
        prev = loop
    if cap:
        face(code, *prev)

# Bead, curved shoulder, tread and sidewall. A continuous outer lip
# turns back into a recessed disc behind the split spokes.
turn([(-.145,.339),(-.108,.429),(.101,.438),(.139,.416),(.156,.366),(.162,.289)],20,.10)
turn([(.160,.293),(.178,.273),(.141,.246)],20,.34)
turn([(.137,.25)],20,.80,True)
turn([(.15,.098),(.202,.081)],10,.54,True)
# Closed face on the cast rim, two flared fingers and an inner web.
for i in range(5):
    theta = i*tau/5
    for s in [-1,1]:
        a = polar(.201,.074,theta)
        b = polar(.188,.132,theta+s*.047)
        c = polar(.173,.268,theta+s*.188)
        d = polar(.171,.27,theta+s*.348)
        e = polar(.178,.131,theta+s*.269)
        f = polar(.195,.078,theta+s*.31)
        g = polar(.142,.249,theta+s*.182)
        h = polar(.142,.13,theta+s*.042)
        for seq, code in [([a,b,e,f],.54),([b,c,d,e],.54),([b,h,g,c],.34)]:
            face(code, *(seq if s==1 else seq[::-1]))
mesh = bpy.data.meshes.new('Winter alloy')
mesh.from_pydata(verts,[],faces)
mesh.update()
uv = mesh.uv_layers.new(name="Finish")
for poly, code in zip(mesh.polygons,codes):
    poly.use_smooth = code == .1
    for loop in poly.loop_indices:
        co = mesh.vertices[mesh.loops[loop].vertex_index].co
        # Separate lanes for rubber, turned edges, spokes and brake disc.
        uv.data[loop].uv = (code+.1*co.y, .5+co.z)
wheel = bpy.data.objects.new('CastWheel',mesh)
bpy.context.scene.collection.objects.link(wheel)
bpy.context.view_layer.objects.active = wheel
wheel.select_set(True)
mesh.calc_loop_triangles()
print("Wheel triangles",len(mesh.loop_triangles))
bpy.ops.wm.save_as_mainfile(filepath=str(out/'wheel.blend'))
