"""bpy orthographic L2 diffuse cutouts, from the same near tree and CC0 plates.
blender -b --factory-startup -t 2 --python-exit-code 1 -P tools/country/canopy.py
"""
import bpy, bmesh
from mathutils import Vector
from math import pi
from pathlib import Path
root=Path(__file__).resolve().parents[2]/"assets"
for species in ["silver_fir","broadleaf"]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    # All four quadrants are actual 3D renders. Fit two mature forms,
    # a quarter-turn contour and a dead crown on the same root plane.
    for quadrant,index in enumerate([0,1,0,1]):
        bpy.ops.object.select_all(action="DESELECT")
        bpy.ops.import_scene.gltf(filepath=str(root/"environment"/(species+"_%d_near.glb"%index)))
        for obj in list(bpy.context.selected_objects):
            if obj.type!="MESH": continue
            obj.rotation_mode='XYZ'
            obj.rotation_euler.z=[0.,.52,pi*.53,-.81][quadrant]
            obj.location+=Vector((6.7 if quadrant%2 else -6.7,0,-6.7 if quadrant>=2 else 6.7))
            if quadrant==3:
                bm=bmesh.new()
                bm.from_mesh(obj.data)
                bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index==1],context='FACES')
                bm.to_mesh(obj.data)
                bm.free()
            for j,m in enumerate(obj.data.materials):
                m.use_nodes=True
                nodes=m.node_tree.nodes
                links=m.node_tree.links
                leaves=j==1
                diffuse=root/"environment"/"bark.jpg"
                if leaves: diffuse=root/("two_city_v5/fir.png" if species=="silver_fir" else "environment/broadleaf_foliage.png")
                tex=nodes.new("ShaderNodeTexImage")
                tex.image=bpy.data.images.load(str(diffuse))
                shader=nodes.new("ShaderNodeBsdfDiffuse")
                out=next(n for n in nodes if n.type=="OUTPUT_MATERIAL")
                links.new(tex.outputs['Color'],shader.inputs[0])
                if leaves:
                    alpha=nodes.new("ShaderNodeMath")
                    alpha.operation='GREATER_THAN'
                    links.new(tex.outputs["Alpha"],alpha.inputs[0])
                    alpha.inputs[1].default_value=.35
                    mix=nodes.new("ShaderNodeMixShader")
                    links.new(alpha.outputs[0],mix.inputs[0])
                    links.new(nodes.new("ShaderNodeBsdfTransparent").outputs[0],mix.inputs[1])
                    links.new(shader.outputs[0],mix.inputs[2])
                    shader=mix
                links.new(shader.outputs[0],out.inputs['Surface'])
    scene.world=bpy.data.worlds.new("Overcast")
    scene.world.color=(1.9,2.05,2.12)
    bpy.ops.object.camera_add(location=(0,-20,5.24),rotation=(1.57079632679,0,0))
    scene.camera=bpy.context.object
    scene.camera.data.type="ORTHO"
    scene.camera.data.ortho_scale=26.8
    scene.render.engine="CYCLES"
    scene.cycles.samples=12
    scene.cycles.use_denoising=False
    scene.cycles.max_bounces=1
    scene.cycles.transparent_max_bounces=24
    scene.render.resolution_x=scene.render.resolution_y=768
    scene.render.resolution_percentage=100
    scene.render.film_transparent=True
    scene.view_settings.view_transform='Standard'
    scene.render.image_settings.file_format="PNG"
    scene.render.image_settings.color_mode="RGBA"
    scene.render.filepath=str(root/"country"/(species+".baked.png"))
    bpy.ops.render.render(write_still=True)
    Path(scene.render.filepath).replace(root/"country"/(species+".png"))
