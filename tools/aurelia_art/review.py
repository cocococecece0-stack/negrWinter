"""Small internal Cycles contact views from the exported GLB, no game capture."""
import bpy,sys
from mathutils import Vector as V
source,directory=sys.argv[-2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.samples=3
s.render.resolution_x=s.render.resolution_y=240
s.render.resolution_percentage=100
s.render.film_transparent=True
s.world=bpy.data.worlds.new('Sky')
s.world.color=(.33,.33,.33)
bpy.ops.object.light_add(type='SUN',location=(5,-6,12))
bpy.context.object.data.energy=3.3
bpy.context.object.rotation_euler=(.46,.51,.14)
bpy.ops.object.camera_add()
cam=s.camera=bpy.context.object
cam.data.type='ORTHO'
for name,h,d in [('Cistern',4.92,11.15),('Chiller',1.15,6.97)]:
    for m in s.objects:
        if m.type=='MESH':m.hide_render=m.name!=name
    ob=s.objects[name]
    assert abs(min((ob.matrix_world@v.co).z for v in ob.data.vertices))<.005
    print('ROUNDTRIP',name,ob.dimensions[:],len(ob.data.uv_layers))
    for n,direction in enumerate([(0,-1,0),(1,0,0),(-.8,.7,.66),(.3,-1,.45)]):
        cam.data.ortho_scale=d
        center=V((0,0,h))
        cam.location=center+V(direction)*18
        cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler()
        s.render.filepath=directory+'/'+name+str(n)+'.png'
        bpy.ops.render.render(write_still=True)
