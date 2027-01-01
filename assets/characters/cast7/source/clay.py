"""Blender 5.3.1 neutral geometry check. Reference FBX stays outside res://."""
from pathlib import Path
import bpy
from mathutils import Vector
import hashlib
import math
import sys

args = sys.argv[sys.argv.index('--') + 1:]
folder = Path(args[0])
root = Path(args[1])
pin = {'Female': '2e6ba71fb83a6899e3d4dd35da07fb5b078eef0c4d593f73d70cfc05dc4644cb',
       'Male': '55771cbbcffb8204dcfe450784c8439ee27bfa48efffc48d325b55ee4bd04388'}
for model in args[2:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    if model in pin:
        path = folder / (model + '_Adult_01.fbx')
        assert hashlib.sha256(path.read_bytes()).hexdigest() == pin[model]
        bpy.ops.import_scene.fbx(filepath=str(path))
    else:
        path = ('characters/hero_v4' if model == 'courier' else 'skins/v4/citizens')
        bpy.ops.import_scene.gltf(filepath=str(root / 'assets' / path / 'mobile' / (model+'.glb')))
    clay = bpy.data.materials.new('Uncoated')
    clay.diffuse_color = (.43,.38,.32,1)
    clay.roughness = .61
    for obj in list(scene.objects):
        if obj.type != 'MESH':
            continue
        mesh = obj.data
        # Exclude alpha cards from the colourless check on both sides.
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(mesh)
        uv = bm.loops.layers.uv.active
        cut = []
        for face in bm.faces:
            if (model in pin and face.material_index == 2) or (model not in pin and uv and
                    obj.name in ('PartnerLocks','Resident','North12') and 4 <= face.loops[0][uv].uv.x < 6):
                cut.append(face)
        bmesh.ops.delete(bm, geom=cut, context='FACES')
        for face in bm.faces:
            face.material_index = 0
        bm.to_mesh(mesh)
        mesh.materials.clear()
        mesh.materials.append(clay)
        bm.free()
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 3
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 248
    scene.render.resolution_y = 286
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new('Sky')
    scene.world.color = (.28,.29,.35)
    # Face forward. The nose sits 36 mm below the comparison centre.
    sign = -1 if model in pin else 1
    focus = Vector((0,{'Female':-.015, 'Male':-.093}.get(model,.06),
                    {'Female':1.615, 'Male':1.685}.get(model,1.618)))
    bpy.ops.object.light_add(type='AREA', location=focus+Vector((sign*.48,sign*.56,.58)))
    lamp = bpy.context.object
    lamp.rotation_euler = (focus-lamp.location).to_track_quat('-Z','Y').to_euler()
    lamp.data.energy = 24
    lamp.data.size = .56
    angle = .52
    bpy.ops.object.camera_add(location=focus+Vector((sign*.8*math.sin(angle),sign*.8*math.cos(angle),.019)))
    camera = bpy.context.object
    camera.rotation_euler = (focus-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.lens = 83
    scene.camera = camera
    scene.render.filepath = str(folder / ('clay_'+model+'.png'))
    bpy.ops.render.render(write_still=True)
