"""Original industrial asset smoke fixture; not a production game scene."""
import sys, math
from pathlib import Path
import bpy
from mathutils import Vector
out = Path(sys.argv[sys.argv.index("--")+1]).resolve()
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def material(name, color, metallic=0., roughness=.65):
    m = bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*color,1)
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = roughness
    return m

wall=material("Weathered cast concrete",(.32,.32,.29),0,.85)
steel=material("Oxide red painted steel",(.28,.055,.026),.55,.4)
metal=material("Brushed metal",(.17,.21,.23),.8,.3)
glass=material("Opaque tinted window",(.05,.14,.19),.3,.22)
floor=material("Rough basalt",(.16,.18,.19),0,.85)
rubber=material("Gasket",(.018,.021,.023),.0,.93)
glow=material("Warm luminaire",(.8,.54,.22),0,.35)
p=glow.node_tree.nodes.get("Principled BSDF")
p.inputs["Emission Color"].default_value=(.95,.45,.08,1)
p.inputs["Emission Strength"].default_value=2.

def activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True); bpy.context.view_layer.objects.active=obj

def cube(name, loc, dims, mat, bevel=.02):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=bpy.context.object; o.name=name; o.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(mat)
    if bevel:
        mod=o.modifiers.new("Manufactured edges","BEVEL"); mod.width=bevel; mod.segments=3
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return o

def beam(name,a,b,width,mat):
    a,b=Vector(a),Vector(b)
    o=cube(name,(a+b)/2,(width,width,(b-a).length),mat,.008)
    o.rotation_euler=(b-a).to_track_quat("Z","Y").to_euler();return o

slab=cube("Workshop concrete facade",(0,0,1.6),(6.0,.38,3.2),wall,.035)
cube("Ground slab",(0,0,-.15),(7.6,4.0,.3),floor,.035)
for i,x in enumerate((-2.8,0,2.8)):
    cube(f"Column {i}",(x,-.36,1.6),(.27,.35,3.2),steel,.035)
    cube(f"Base plate {i}",(x,-.40,.11),(.48,.54,.22),metal,.025)
cube("Roof fascia",(0,-.35,3.25),(6.4,.75,.24),steel,.04)
cube("Roof slab",(0,.52,3.40),(6.5,2.2,.14),metal,.035)
for x in (-2.3,-1.25,1.25,2.3):
    cube("Window reveal",(x,-.24,2.13),(.93,.13,1.35),metal)
    cube("Tinted pane",(x,-.325,2.13),(.80,.035,1.14),glass,.008)
    for z in (1.73,2.53):
        cube("Window cross rail",(x,-.37,z),(.84,.06,.055),metal,.005)
    cube("Window mullion",(x,-.37,2.13),(.05,.06,1.15),metal,.005)
for x in (-2.4,-1.2,0,1.2,2.4):
    beam("Roof diagonal strut",(x,-.72,2.8),(x,-1.3,3.26),.08,steel)
    cube("Eave light",(x,-1.1,3.10),(.29,.19,.12),glow)
for x in (-2.5,2.5):
    cube("Vent body",(x,-.29,.68),(.77,.17,.62),metal,.012)
    for k in range(7):
        cube("Vent slat",(x,-.41,.43+k*.08),(.64,.055,.05),rubber,.003)

# High-detail valve fixture gives a deterministic decimation target.
bpy.ops.mesh.primitive_torus_add(major_radius=.31,minor_radius=.07,major_segments=80,minor_segments=32,location=(.87,-.65,.85),rotation=(math.pi/2,0,0))
valve=bpy.context.object; valve.name="Valve wheel high-detail"; valve.data.materials.append(steel)
for x in (-.24,.24):
    beam("Pipe support",(.87+x,-.65,.8),(.87+x,-.24,.8),.09,metal)
for angle in (0,math.pi/2,math.pi,3*math.pi/2):
    beam("Valve spoke",(.87,-.65,.85),(.87+.3*math.cos(angle),-.65,.85+.3*math.sin(angle)),.035,metal)

# Real UV unwrap and CPU-baked procedural material, using an emissive bake to capture albedo.
activate(slab); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(island_margin=.03); bpy.ops.object.mode_set(mode="OBJECT")
nodes=wall.node_tree.nodes; links=wall.node_tree.links
outnode=nodes.get("Material Output"); principled=nodes.get("Principled BSDF")
noise=nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value=45
ramp=nodes.new("ShaderNodeValToRGB"); ramp.color_ramp.elements[0].color=(.16,.15,.13,1); ramp.color_ramp.elements[1].color=(.42,.41,.36,1)
links.new(noise.outputs["Fac"],ramp.inputs["Fac"])
emit=nodes.new("ShaderNodeEmission"); links.new(ramp.outputs["Color"],emit.inputs["Color"]); links.new(emit.outputs[0],outnode.inputs["Surface"])
image=bpy.data.images.new("Concrete baked albedo",width=256,height=256,alpha=False)
tex=nodes.new("ShaderNodeTexImage"); tex.image=image; nodes.active=tex
scene.render.engine="CYCLES"; scene.cycles.device="CPU"; scene.cycles.samples=8
bpy.ops.object.bake(type="EMIT")
image.filepath_raw=str(out/"concrete_albedo.png");image.file_format="PNG";image.save();image.pack()
links.new(principled.outputs["BSDF"],outnode.inputs["Surface"])
links.new(tex.outputs["Color"],principled.inputs["Base Color"])
nodes.remove(emit); nodes.remove(noise); nodes.remove(ramp)
# Production-style trim map, visibly textured and deliberately larger than mobile budget.
# Bundled Blender numpy is used only to make this original fixture texture.
import numpy as np
w,h=2048,1024
rng=np.random.default_rng(431)
grain=(rng.random((h,w),dtype=np.float32)-.5)*.06
stripe=np.sin(np.arange(w,dtype=np.float32)[None,:]*.038)*.025
pixels=np.ones((h,w,4),dtype=np.float32)
for channel,base in enumerate((.28,.055,.026)):
    pixels[:,:,channel]=np.clip(base+grain+stripe,0,1)
trim=bpy.data.images.new("Industrial trim albedo",width=w,height=h,alpha=False)
trim.pixels.foreach_set(pixels.ravel())
trim.filepath_raw=str(out/"industrial_trim.png");trim.file_format="PNG";trim.save();trim.pack()
st=steel.node_tree.nodes.new("ShaderNodeTexImage");st.image=trim
steel.node_tree.links.new(st.outputs["Color"],steel.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])


# Animated skinned demo shutter panel: one deform bone with keyframes, retained by both exports.
shutter=cube("Animated shutter",(0,-.43,.85),(1.20,.12,1.5),metal,.025)
arm=bpy.data.armatures.new("Shutter armature"); rig=bpy.data.objects.new("Shutter rig",arm);scene.collection.objects.link(rig)
rig.location=(0,-.43,.1); activate(rig)
bpy.ops.object.mode_set(mode="EDIT"); bone=arm.edit_bones.new("Slide");bone.head=(0,0,0);bone.tail=(0,0,1);bpy.ops.object.mode_set(mode="OBJECT")
group=shutter.vertex_groups.new(name="Slide");group.add(list(range(len(shutter.data.vertices))),1,"REPLACE")
mod=shutter.modifiers.new("Skin","ARMATURE");mod.object=rig
pb=rig.pose.bones["Slide"]
for frame,offset in [(1,0),(24,.62),(48,0)]:
    pb.location=(0,offset,0);pb.keyframe_insert(data_path="location",frame=frame)
if rig.animation_data and rig.animation_data.action: rig.animation_data.action.name="Shutter_open_close"
scene.frame_start=1;scene.frame_end=48; scene.frame_set(1)

# Godot import naming convention; only this proxy becomes static collision.
proxy=cube("Workshop_wall-colonly",(0,0,1.6),(6,.38,3.2),wall,0)
proxy.hide_render=True
# Studio lighting and camera for independently rendered asset preview.
def point_at(obj,p): obj.rotation_euler=(Vector(p)-obj.location).to_track_quat("-Z","Y").to_euler()
bpy.ops.object.camera_add(location=(7.7,-10.5,5.7));cam=bpy.context.object;point_at(cam,(0,-.1,1.45));cam.data.lens=52;scene.camera=cam
for loc,energy,size in [((0,-5,7),1800,5),((5,1,4),1100,4),((-6,-1,3),650,3)]:
    bpy.ops.object.light_add(type="AREA",location=loc);lamp=bpy.context.object;lamp.data.energy=energy;lamp.data.shape="DISK";lamp.data.size=size;point_at(lamp,(0,0,1.3))
scene.world=bpy.data.worlds.new("Studio ambient");scene.world.use_nodes=True; scene.world.node_tree.nodes.get("Background").inputs[0].default_value=(.13,.16,.20,1)
scene.render.resolution_x=720;scene.render.resolution_y=480;scene.render.resolution_percentage=100
scene.cycles.samples=24;scene.cycles.use_denoising=True
scene.render.image_settings.file_format="PNG";scene.render.filepath=str(out/"blender-preview.png")
bpy.ops.wm.save_as_mainfile(filepath=str(out/"demo.blend"))
bpy.ops.render.render(write_still=True)
print("DEMO_PASS UV bake PBR mesh rig animation collision preview",out)
