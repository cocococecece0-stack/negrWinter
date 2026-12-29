"""Blender 5.3.1. cloud.sh run .../van.py -- CesiumMilkTruck.glb /out/dir
Source attribution, licence and original SHA-256 are in assets/transport/README.md.
The original embedded decal map is never exported. Preserve its OEM panel UV.
"""
import bpy, bmesh, math, sys
from mathutils import Matrix, Vector
from pathlib import Path

src, out = [Path(f).resolve() for f in sys.argv[sys.argv.index('--')+1:]]
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
world = bpy.context.scene
world.unit_settings.system = 'METRIC'
world.render.engine = 'CYCLES'
world.cycles.samples = 1
bpy.ops.import_scene.gltf(filepath=str(src))
body = bpy.data.objects['Cesium_Milk_Truck']
texture = next(n.image for n in body.material_slots[0].material.node_tree.nodes if n.type=='TEX_IMAGE')
# Re-bake the decal layer without trademarks. Emission only, no lights/AO.
bpy.ops.mesh.primitive_plane_add()
sheet = bpy.context.object
mat = bpy.data.materials.new('Transfer')
mat.use_nodes = True
sheet.data.materials.append(mat)
g = mat.node_tree
def node(kind):
    return g.nodes.new('ShaderNode'+kind)
def link(src, dst, socket=0):
    g.links.new(src,dst.inputs[socket])
im = node('TexImage')
im.image = texture
uv = node('TexCoord').outputs['UV']
colour = im.outputs[0]
for x,y,r in [(.35,.133,.091),(.4,.544,.093),(.61,.80,.096),(.11,.784,.111)]:
    dist = node('VectorMath')
    dist.operation = 'DISTANCE'
    link(uv,dist)
    dist.inputs[1].default_value=(x,1-y,0)
    mask = node('Math')
    mask.operation = 'LESS_THAN'
    link(dist.outputs['Value'],mask)
    mask.inputs[1].default_value=r
    mix = node('MixRGB')
    link(mask.outputs[0],mix)
    link(colour,mix,1)
    mix.inputs[2].default_value=(1.,1.,1.,1)
    colour = mix.outputs[0]
emit = node('Emission')
link(colour,emit)
link(emit.outputs[0],g.nodes['Material Output'],'Surface')
baked = node('TexImage')
baked.image = bpy.data.images.new('Service enamel',512,512,alpha=False)
g.nodes.active=baked
bpy.ops.object.bake(type='EMIT',margin=2)
baked.image.filepath_raw = str(out/'service.png')
baked.image.file_format = 'PNG'
baked.image.save()
bpy.data.objects.remove(sheet,do_unlink=True)
# One draw. Label connected axles for rigid rotation around the measured
# pivots in the vehicle shader. Blender +Y becomes Godot -Z.
parts = [o for o in world.objects if o.type=='MESH']
poses = {o: o.matrix_world.copy() for o in parts}
for o in parts:
    o.data=o.data.copy()
    m = Matrix.Rotation(math.pi,4,'Z') @ poses[o]
    o.parent = None
    o.animation_data_clear()
    o.matrix_world=Matrix.Identity(4)
    o.data.transform(m)
    mesh=o.data
    tag=mesh.color_attributes.new(name='COLOR_0',type='FLOAT_COLOR',domain='CORNER')
    for face in mesh.polygons:
        if o is body:
            tint = [(1,0,0,1),(0,0,0,1),(.5,0,0,1)][face.material_index]
        else:
            tint=(0,1,0,1) if m.translation.y>0 else (0,0,1,1)
        for k in face.loop_indices:
            tag.data[k].color=tint
    mesh.materials.clear()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.00003)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    for e in bm.edges:
        if e.is_manifold: e.smooth=e.calc_face_angle()<math.radians(38)
    bm.to_mesh(mesh)
    bm.free()
    if o is body:
        b=o.modifiers.new('Panel returns','BEVEL')
        b.segments=1
        b.width=.007
        b.limit_method='ANGLE'
        b.angle_limit=math.radians(42)
    n=o.modifiers.new('Casting','WEIGHTED_NORMAL')
    n.keep_sharp=True
    bpy.context.view_layer.objects.active=o
    for mod in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
for o in list(world.objects):
    if o not in parts: bpy.data.objects.remove(o,do_unlink=True)
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active=body
bpy.ops.object.join()
body.name='Service'
body.data.name='Delivery'
mat=bpy.data.materials.new('Enamel')
mat.use_nodes=True
nodes=mat.node_tree
attr=nodes.nodes.new('ShaderNodeVertexColor')
attr.layer_name='COLOR_0'
nodes.links.new(attr.outputs[0],nodes.nodes['Principled BSDF'].inputs['Base Color'])
body.data.materials.append(mat)
assert min(v.co.z for v in body.data.vertices)>-.015 and body.dimensions.x<2.81
assert 4.82<body.dimensions.y<4.93 and len(body.data.uv_layers)
print('SERVICE',body.dimensions[:],len(body.data.polygons))
bpy.ops.outliner.orphans_purge(do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'service.blend'))
