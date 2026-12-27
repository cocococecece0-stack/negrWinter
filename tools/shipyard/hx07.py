"""Blender source for Xinhai HX-07. Metres, Z up, operator at -Y.
Run with tools/blender/cloud.sh run <this.py> -- /tmp/hx07.blend.
All geometry is original. One export surface with indexed UV tiles and Col.
"""
import bpy, sys, math
from mathutils import Matrix, Vector
from math import sin, cos, pi
from pathlib import Path

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
out.parent.mkdir(parents=True, exist_ok=True)
paint, black, chrome, zinc, yellow, red, green, lens, cyan, ivory, rubber, lip = range(12)
palette = ["24526a","111e28","aab6b7","54636c","efab28","d92118",
           "42e893","112e36","69ebec","eee6cb","23242b","467489"]
objects = []
frame = Matrix.Identity(4)
deg = pi / 180

def part(name, loc, tone, bevel=0, rot=(0,0,0)):
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = rot
    obj.location = loc
    obj.matrix_world = frame @ obj.matrix_basis
    if bevel:
        mod = obj.modifiers.new("Rolled edge", "BEVEL")
        mod.width = bevel
        mod.segments = 2 if bevel >= .018 else 1
        mod.harden_normals = True
        mod.use_clamp_overlap = True
    objects.append((obj, tone))

def box(name, loc, size, tone, bevel=0, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1)
    obj = bpy.context.object
    obj.data.transform(Matrix.Diagonal((*size,1)))
    part(name, loc, tone, bevel, rot)

def disc(name, loc, r, h, tone, rot=(0,0,0), n=12, top=None):
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if top is None else top, depth=h)
    part(name, loc, tone, 0, rot)

def cable(name, points, thickness, tone):
    curve = bpy.data.curves.new(name,"CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 4
    curve.bevel_depth = thickness
    curve.bevel_resolution = 1
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points)-1)
    for knot, p in zip(spline.bezier_points,points):
        knot.co = p
        knot.handle_left_type = knot.handle_right_type = "AUTO"
    ob = bpy.data.objects.new(name,curve)
    bpy.context.collection.objects.link(ob)
    ob.matrix_world = frame
    objects.append((ob,tone))

front = (pi/2,0,0)
side = (0,pi/2,0)
# Recessed toe kick, steel plinth, paired access doors.
box("Foot",(0,0,.018),(1.94,.737,.17),black,.024)
box("Kick",(0,0,.133),(1.82,.63,.125),zinc,.013)
box("Weldment",(0,.015,.552),(1.945,.682,.803),paint,.036)
box("Gasket",(0,-.328,.543),(1.853,.025,.716),rubber,.009)
for s in (-1,1):
    x = s*.455
    box("Door",(x,-.349,.542),(.888,.036,.682),lip,.016)
    box("Recess",(x,-.368,.542),(.839,.012,.624),paint,.005)
    for z in (.335,.762):
        disc("Hinge",(s*.903,-.369,z),.018,.129,chrome,n=8)
        disc("Hinge sleeve",(s*.903,-.369,z),.02,.041,zinc,n=8)
    disc("Lock bezel",(s*.103,-.383,.684),.041,.021,zinc,front)
    disc("Key",(s*.103,-.397,.684),.029,.009,chrome,front,n=8)
    box("Key slot",(s*.103,-.403,.684),(.005,.003,.029),black)
    cable("Grab",[(s*.162,-.377,.515),(s*.162,-.424,.522),
                  (s*.162,-.424,.657),(s*.162,-.377,.663)],.012,chrome)
    for j in range(5):
        z = .299 + j*.043
        box("Vent",(s*.535,-.376,z),(.51,.009,.023),black)
        box("Fold",(s*.535,-.387,z+.012),(.516,.029,.011),lip,0,(.41,0,0))
    for j in range(6):
        z = .48 + j*.053
        box("Return",(s*.976,.037,z),(.011,.387,.033),black)
        box("Louvre",(s*.987,.037,z+.016),(.033,.401,.011),lip,0,(0,s*.47,0))
    for y in (-.22,.22):
        disc("Anchor",(s*.899,y,.107),.036,.022,chrome,n=6)
# Cable gland on the approach side, flexible service loop, spring sleeve.
for z in (.802,.291):
    disc("Gland",(-.996,-.214,z),.042,.073,zinc,side,n=8)
    for i in range(3):
        disc("Strain relief",(-1.039-i*.015,-.214,z),.032-i*.002,.012,rubber,side,n=8)
cable("Power lead",[(-1.065,-.214,.802),(-1.144,-.215,.774),(-1.17,-.241,.555),
                     (-1.137,-.222,.261),(-1.065,-.214,.291)],.019,rubber)
# Sloping wedge closes the back and both sides of the console.
bpy.ops.mesh.primitive_cube_add(size=1)
for v in bpy.context.object.data.vertices:
    v.co.x *= 2.005
    v.co.y *= .743
    v.co.z = .89 if v.co.z<0 else 1.086+v.co.y*.46
part("Desk",(0,0,0),paint,.018)
frame = Matrix.Translation((0,0,1.101)) @ Matrix.Rotation(.431,4,'X')
box("Bumper",(0,0,0),(2.082,.903,.098),yellow,.024)
box("Seal",(0,0,.054),(2.031,.856,.028),rubber,.012)
box("Faceplate",(0,0,.077),(2.004,.828,.027),zinc,.012)
for x in (-.954,-.364,.364,.954):
    for y in (-.366,.366):
        disc("Washer",(x,y,.094),.019,.008,black,n=10)
        disc("Bolt",(x,y,.102),.014,.011,chrome,n=6)
        box("Slot",(x,y,.108),(.017,.003,.001),black)
# Illuminated analogue load meter. The pointer and graduation marks are geometry.
box("Meter rim",(0,.123,.114),(.651,.421,.063),black,.026)
box("Bezel",(0,.123,.147),(.604,.371,.024),chrome,.011)
box("Window",(0,.123,.16),(.567,.335,.012),lens,.005)
for j in range(21):
    a = (j-10)*.119
    p = (.249*sin(a),-.019+.249*cos(a),.169)
    box("Scale",p,(.009,.047 if j%5==0 else .025,.005),red if j>16 else ivory,0,(0,0,-a))
box("Needle",(-.036,.094,.174),(.012,.226,.006),yellow,0,(0,0,.32))
disc("Hub",(0,-.014,.178),.026,.014,chrome)
for i in range(7):
    x = (i-3)*.079
    box("Annunciator",(x,-.184,.104),(.067,.072,.027),black,.007)
    box("Lamp",(x,-.184,.123),(.053,.054,.015),[green,green,green,cyan,cyan,yellow,red][i],.005)
# Gated joysticks, bellows, pivot rods and offset moulded grips.
for s in (-1,1):
    x = s*.513
    disc("Gate",(x,-.125,.113),.131,.042,black,n=20)
    disc("Escutcheon",(x,-.125,.138),.121,.018,chrome,n=20)
    for j in range(4):
        r = .106-.017*j
        disc("Bellow",(x,-.125,.163+j*.028),r,.033,rubber,n=12,top=r-.024)
    disc("Lever",(x,-.125,.304),.021,.133,chrome)
    disc("Grip",(x,-.125,.414),.055,.132,black,n=12,top=.061)
    disc("Top",(x,-.125,.486),.061,.016,yellow,n=12,top=.048)
    for i in range(3):
        a = s*(.475+i*.159)
        disc("Switch collar",(a,.208,.106),.052,.028,black)
        disc("Trim",(a,.208,.127),.044,.017,chrome)
        if i==2:
            disc("Toggle",(a,.224,.169),.015,.096,black,(-.41,0,0),8)
        else:
            disc("Push",(a,.208,.151),.036,.034,green if i==0 else red,n=12,top=.031)
disc("Emergency field",(.817,-.132,.106),.117,.027,yellow,n=24)
disc("Stop stem",(.817,-.132,.151),.053,.09,black)
disc("Stop",(.817,-.132,.218),.093,.075,red,n=20,top=.106)
disc("Mushroom",(.817,-.132,.264),.106,.022,red,n=20,top=.085)
box("ID plate",(-.819,-.143,.099),(.216,.219,.013),black,.005)
for j,w in enumerate((.149,.112,.128,.067)):
    box("Plate lines",(-.892+w/2,-.093-j*.033,.107),(w,.011,.004),ivory)
# Bake the bevels, cable sweeps and rigid transforms. Index each finish by
# horizontal UV tile, giving the game one draw surface with metric UVs.
bpy.context.view_layer.update()
graph = bpy.context.evaluated_depsgraph_get()
verts, faces, ids = [], [], []
for obj, tone in objects:
    ev = obj.evaluated_get(graph)
    mesh = ev.to_mesh()
    off = len(verts)
    verts.extend(ev.matrix_world @ v.co for v in mesh.vertices)
    for poly in mesh.polygons:
        faces.append([off+i for i in poly.vertices])
        ids.append(tone)
    ev.to_mesh_clear()
    bpy.data.objects.remove(obj,do_unlink=True)
mesh = bpy.data.meshes.new("HX07")
mesh.from_pydata(verts,[],faces)
mesh.update()
uv = mesh.uv_layers.new(name="Metres")
cols = mesh.color_attributes.new(name="Col",type="BYTE_COLOR",domain="CORNER")
for f, tone in zip(mesh.polygons,ids):
    n = f.normal
    u = Vector((0,1,0) if abs(n.z)>.95 else (0,0,1)).cross(n).normalized()
    v = n.cross(u)
    col = tuple(int(palette[tone][i:i+2],16)/255 for i in (0,2,4))+(1.,)
    for idx in f.loop_indices:
        p = mesh.vertices[mesh.loops[idx].vertex_index].co
        uv.data[idx].uv = (tone+.5+.29*p.dot(u),.5+.29*p.dot(v))
        cols.data[idx].color_srgb = col
asset = bpy.data.objects.new("HX07",mesh)
bpy.context.collection.objects.link(asset)
mat = bpy.data.materials.new("HX07-enamel")
mat.use_nodes = True
node = mat.node_tree.nodes.new("ShaderNodeVertexColor")
node.layer_name = "Col"
bsdf = mat.node_tree.nodes.get("Principled BSDF")
mat.node_tree.links.new(node.outputs["Color"],bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value=.39
bsdf.inputs["Metallic"].default_value=.43
mesh.materials.append(mat)
bpy.context.view_layer.objects.active=asset
asset.select_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(out),compress=True)
