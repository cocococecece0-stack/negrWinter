"""Four Cycles interior cards. Run in Blender 5.3.1 with -- CACHE OUTPUT_DIR."""
from pathlib import Path
import sys
from math import pi, cos, sin
from mathutils import Vector
import bpy
import numpy as np

cache, out = [Path(v).resolve() for v in sys.argv[sys.argv.index("--")+1:]]
assets = Path(__file__).resolve().parents[2]/"assets"
atlas = np.ones((1024,1024,4),np.float32)

def finish(name, rgb, metal=0, rough=.42, glow=0, scan=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bs = nodes.get("Principled BSDF")
    def set_input(k,v):
        bs.inputs[k].default_value = v
    set_input("Base Color",(*rgb,1))
    set_input("Metallic",metal)
    set_input("Roughness",rough)
    if glow:
        set_input("Emission Color",(*rgb,1))
        set_input("Emission Strength",glow)
    if scan:
        tex = nodes.new("ShaderNodeTexImage")
        tex.image=bpy.data.images.load(str(assets/"streets"/(scan+"_diff_1k.jpg")))
        tex.projection="BOX"
        tex.projection_blend=.1
        coords=nodes.new("ShaderNodeTexCoord")
        mat.node_tree.links.new(coords.outputs["Object"],tex.inputs["Vector"])
        mat.node_tree.links.new(tex.outputs["Color"],bs.inputs["Base Color"])
    return mat

def surface(mat,r=.008):
    obj=bpy.context.object
    obj.data.materials.append(mat)
    if r:
        mod=obj.modifiers.new("Roundover","BEVEL")
        mod.width=r
        mod.segments=3
        obj.modifiers.new("Highlights","WEIGHTED_NORMAL").keep_sharp=True
    return obj

def box(p, size, mat, angle=0, r=.009):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p)
    obj=bpy.context.object
    obj.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    obj.rotation_euler.y=angle
    return surface(mat,r)

def roundel(p,r,h,mat,front=False):
    bpy.ops.mesh.primitive_cylinder_add(vertices=48,radius=r,depth=h,location=p,
                                      rotation=(pi/2 if front else 0,0,0))
    return surface(mat,min(.009,h*.25))

def light(p, target, energy, rgb, width):
    bpy.ops.object.light_add(type="AREA",location=p)
    obj=bpy.context.object
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
    obj.data.color=rgb
    obj.data.energy=energy
    obj.data.size=width

def pendant(x,y,z):
    roundel((x,y,(4.12+z)/2),.014,4.12-z,ink)
    roundel((x,y,z+.13),.063,.22,gold)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=16,radius=.15,location=(x,y,z))
    surface(lit,0)
    roundel((x,y,z+.056),.184,.064,gold)

def plant(x,y,z,height,turn):
    for obj in plant_parts:
        clone=obj.copy()
        scene.collection.objects.link(clone)
        clone.hide_render=False
        clone.scale*=height/plant_height
        clone.location=Vector((x,y,z))
        clone.rotation_euler.z+=turn

for district in range(4):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.unit_settings.system="METRIC"
    scene.render.engine='CYCLES'
    scene.cycles.samples=12
    scene.cycles.max_bounces=4
    scene.cycles.use_denoising=True
    scene.render.resolution_x=scene.render.resolution_y=512
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='AgX'
    scene.world=bpy.data.worlds.new("Courtyard")
    scene.world.color=(.1,.12,.17)
    bpy.ops.import_scene.gltf(filepath=str(cache/"potted_plant_01/potted_plant_01.gltf"))
    plant_parts=list(bpy.context.selected_objects)
    plant_height=max((o.matrix_world@Vector(p)).z for o in plant_parts for p in o.bound_box)
    for o in plant_parts:o.hide_render=True
    wood=finish("Oak",(.17,.08,.03),scan="dark_wood")
    slab=finish("Limestone",(.51,.49,.46),scan="concrete_slab_wall_02")
    ink=finish("Graphite",(.025,.036,.039),.37)
    white=finish("Ivory",(.82,.78,.667),rough=.32)
    gold=finish("Champagne brass",(.78,.434,.177),.84,.25)
    lit=finish("Opal",(.97,.671,.362),glow=5.)
    accent=finish("Enamel",[(.047,.119,.13),(.287,.067,.032),(.053,.196,.125),(.03,.107,.235)][district])
    box((0,1,-.06),(6,7,.12),slab)
    box((0,1,4.19),(6,7,.16),ink)
    box((0,3.65,2.02),(5.9,.21,4.2),accent)
    for sign in [-1,1]:
        box((sign*2.84,1,2.05),(.18,5.2,4.1),wood)
        for j in range(7):
            box((sign*(1.81+.14*j),3.44,1.99),(.068,.16,4.),gold if j%3==0 else wood)
        box((sign*2.67,1.3,3.91),(.054,4.4,.06),lit)
    for j in range(6):
        box((0,-1.2+.91*j,4.037),(5.58,.15,.17),wood)
    light((0,-3.5,2.65),(0,1.7,1.4),275,(.69,.82,1),4)
    light((.2,.8,3.92),(0,2.,.76),390,(1,.72,.46) if district<2 else (1,.86,.74),2.9)
    light((-.75,2.45,3.68),(0,3.5,1.77),175,(1,.65,.38),1.55)
    if district==0:
        # Brass clock suspended in front of a fluted banking hall.
        roundel((0,3.2,2.39),1.01,.11,gold,True)
        roundel((0,3.13,2.39),.956,.052,ink,True)
        for i in range(60):
            a=pi*i/30
            box((.85*sin(a),3.088,2.39+.85*cos(a)),(.032,.023,.133 if i%5==0 else .046),lit if i%5==0 else gold,a)
        for a,l in [(-.93,.53),(1.13,.74)]:
            box((l*.5*sin(a),3.04,2.39+l*.5*cos(a)),(.044,.056,l),white,a)
        roundel((0,3.,2.39),.084,.081,gold,True)
        box((0,.64,.538),(3.68,.78,1.075),wood)
        for j in range(23):box((.15*(j-11),.22,.56),(.021,.044,.965),gold)
        box((0,.64,1.12),(3.85,.93,.104),slab)
        for x in [-1.68,1.68]:
            pendant(x,.49,2.72)
            plant(x*1.31,.56,0,1.9,x)
    elif district==1:
        # Copper roaster, built-in shelving, tins and coffee service.
        for k in range(4):
            z=.95+.525*k
            box((0,2.87,z),(4.29,.47,.054),wood)
            box((0,2.64,z-.047),(4.16,.025,.033),lit)
            for j in range(14):
                x=(j-6.5)*.289
                h=.17+.056*((j+2*k)%4)
                roundel((x,2.84,z+.03+h*.5),.107,h,[white,accent,ink][(j//3+k)%3])
                roundel((x,2.84,z+.04+h),.11,.022,gold)
        box((0,.72,.51),(4.55,.84,1.02),accent)
        for j in range(13):box(((j-6)*.35,.282,.48),(.024,.044,.91),gold)
        box((0,.72,1.076),(4.66,.936,.104),wood)
        box((.63,.77,1.42),(1.15,.49,.57),gold,r=.066)
        box((.63,.481,1.43),(.99,.09,.288),ink)
        for j in range(5):roundel((.32+j*.16,.69,1.78),.069,.15,white)
        for x in [-1.54,-.65,.65,1.54]:pendant(x,.18,2.95-.2*abs(x))
        plant(-1.53,.62,1.14,.819,.35)
    elif district==2:
        for i in range(3):
            z=.27+.41*i
            y=.16+i*.88
            box((0,y,z/2),(4.4,.72,z),wood)
            box((0,y-.364,z-.05),(4.35,.019,.03),gold)
            for j in range(6):
                x=(j-2.5)*.71
                plant(x,y,z,.56+.177*((j*3+i)%4)+i*.24,j*2.31+i)
        for x in [-1.63,1.63,0.]:pendant(x,.17,3.23)
    else:
        # A scale cutter behind the display glass of the marine showroom.
        roundel((0,3.3,2.08),1.53,.1,lit,True)
        roundel((0,3.2,2.08),1.468,.13,accent,True)
        box((0,.91,.46),(3.83,1.03,.92),slab)
        box((0,.91,.945),(3.95,1.1,.045),gold)
        for x in [-.74,.74]:roundel((x,.87,1.18),.041,.445,gold)
        box((-.16,.87,2.344),(.039,.056,2.39),gold)
        for coords,material in [([(-1.82,1.54),(-1.22,1.26),(1.2,1.26),(1.89,1.59)],wood),
            ([(-1.51,1.68),(-.24,1.68),(-.24,3.21)],white),([(-.066,3.46),(-.066,1.705),(1.67,1.68)],white)]:
            mesh=bpy.data.meshes.new("Sail")
            mesh.from_pydata([(x,.87,z) for x,z in coords],[],[list(range(len(coords)))])
            o=bpy.data.objects.new("Cutter",mesh)
            scene.collection.objects.link(o)
            mesh.materials.append(material)
            o.modifiers.new("Laminate","SOLIDIFY").thickness=.041
        for x in [-2.,2.]:pendant(x,.29,2.65)
    bpy.ops.object.camera_add(location=(0,-5.6,1.88),rotation=(pi/2,0,0))
    scene.camera=bpy.context.object
    scene.camera.data.lens=46
    path=cache/f"room{district}.png"
    scene.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)
    img=bpy.data.images.load(str(path))
    img.colorspace_settings.name="Non-Color"
    card=np.empty((512,512,4),np.float32)
    img.pixels.foreach_get(card.ravel())
    x,y=district%2*512,(1-district//2)*512
    atlas[y:y+512,x:x+512]=card
    print("SHOP",district,card[:,:,:3].mean(),flush=True)
img=bpy.data.images.new("Display",1024,1024,alpha=False)
img.colorspace_settings.name="Non-Color"
img.pixels.foreach_set(atlas.ravel())
img.filepath_raw=str(out/"display.png")
img.file_format='PNG'
img.save()
