"""Blender plough bank. Local +X faces the walk. Z is up. Units in metres.

Run in background with -- <scratch directory>. The lower skirt is buried
below the old road, and either end sinks into grade. No collision mesh.
"""
from pathlib import Path
import sys
import bpy

out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

# Measured in a 10 m bay. Each transverse section is positioned, shaped and
# rolled individually. A second lip remains where the blade broke the bank.
# longitudinal station, peak, crest offset, skirt width, secondary ridge
sections = [
    (-5.0,-.04, .04,.66,0.), (-4.78,.08,-.05,.87,.05),
    (-4.32,.16,-.07,1.10,.13), (-3.76,.20,.03,1.22,.11),
    (-3.35,.21,.02,1.24,.14), (-2.89,.17,-.03,1.06,.14),
    (-2.33,.14,.08,.94,.08), (-1.61,.06,.18,.90,.03),
    (-1.22,.11,.07,.81,.07), (-.73,.17,-.03,1.03,.09),
    (-.12,.23,-.06,1.30,.18), (.21,.205,.03,1.23,.128),
    (.62,.187,.05,1.15,.16), (1.04,.22,.08,1.27,.20),
    (1.44,.18,-.04,1.18,.18), (2.0,.136,.00,1.03,.09),
    (2.52,.146,.09,1.07,.12), (3.17,.185,.02,1.24,.115),
    (3.79,.135,-.07,.96,.092), (4.23,.11,-.05,.89,.075),
    (4.64,.057,.0,.86,.035), (5.,-.04,.05,.7,0.)
]
verts, faces = [], []
for i,(y,h,s,w,r) in enumerate(sections):
    cross = [(-.39+s,-.04),(-.15+s,h*.25),(.05+s,h*.58),
             (.26+s,h),(.39+s,h*.93),(.54+s,h*.69),
             (.72*(.54+s)+.28*w,r),(.36*(.54+s)+.64*w,r*.4),(w,-.042)]
    n = len(cross)
    for j,(x,z) in enumerate(cross):
        if i in (0,len(sections)-1):
            z = -.04
        k = len(verts)
        verts.append((x,y,z))
        if i and j:
            faces.append((k-n-1,k-n,k,k-1))
mesh = bpy.data.meshes.new('PloughCut')
mesh.from_pydata(verts, [], faces)
assert not mesh.validate()
mesh.update()
uv = mesh.uv_layers.new(name='Metres')
for f in mesh.polygons:
    f.use_smooth = True
    assert f.normal.z>0
    for k in f.loop_indices:
        x,y,z = verts[mesh.loops[k].vertex_index]
        uv.data[k].uv = (x,y)
bpy.context.collection.objects.link(bpy.data.objects.new('PloughCut',mesh))
bpy.ops.wm.save_as_mainfile(filepath=str(out/'berm.blend'),compress=True)
print('WINTER_BERM_OK',bpy.app.version_string,len(mesh.polygons)*2)
