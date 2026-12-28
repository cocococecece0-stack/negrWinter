"""Blender 5.3.1. Run with cloud.sh run modules.py -- PHOTO_CACHE OUTPUT."""
import json
import math
import sys
from pathlib import Path
from urllib.parse import urlparse

import bpy
from mathutils import Vector

CACHE, OUT = [Path(arg).resolve() for arg in sys.argv[sys.argv.index("--") + 1:]]
OUT.mkdir(parents=True, exist_ok=True)
SOURCES = json.loads((Path(__file__).resolve().parents[2] / "assets/morozov/facades/SOURCES.json").read_text())["sources"]
# Finish IDs follow architecture_mesh.gd's original eleven slots.
CASING, WOOD, STEEL, SEAL, DECK = range(11, 16)
MATERIALS = {
    CASING: "preconcrete_wall_001", WOOD: "wood_peeling_paint_weathered",
    STEEL: "rusty_metal_sheet", SEAL: None, DECK: "box_profile_metal_sheet",
}
BAY = (20/6, 3.15)
CENTRE = 1.6065


def pbr(slot):
    """Use the same metre repeats and +Y inputs in the portable GLB review kit."""
    name = MATERIALS[slot]
    mat = bpy.data.materials.new(name or "EPDM seal")
    mat.use_nodes = True
    graph = mat.node_tree
    bsdf = graph.nodes.get("Principled BSDF")
    if not name:
        bsdf.inputs["Base Color"].default_value = (.018, .016, .014, 1)
        bsdf.inputs["Roughness"].default_value = .91
        return mat
    for channel in ("diffuse", "nor_gl", "arm"):
        image = graph.nodes.new("ShaderNodeTexImage")
        source = SOURCES[name]["files"][channel]
        image.image = bpy.data.images.load(str(CACHE / Path(urlparse(source["url"]).path).name), check_existing=True)
        if channel != "diffuse":
            image.image.colorspace_settings.name = "Non-Color"
        if channel == "diffuse":
            graph.links.new(image.outputs[0], bsdf.inputs["Base Color"])
        elif channel == "nor_gl":
            normal = graph.nodes.new("ShaderNodeNormalMap")
            normal.inputs["Strength"].default_value = .63
            graph.links.new(image.outputs[0], normal.inputs["Color"])
            graph.links.new(normal.outputs[0], bsdf.inputs["Normal"])
        else:
            split = graph.nodes.new("ShaderNodeSeparateColor")
            graph.links.new(image.outputs[0], split.inputs[0])
            graph.links.new(split.outputs[1], bsdf.inputs["Roughness"])
            graph.links.new(split.outputs[2], bsdf.inputs["Metallic"])
    return mat


class Part:
    """Model in metres with +Y up, +Z facing the viewer. Store in Blender Z-up."""
    def __init__(self, name):
        self.name = name
        self.points, self.faces, self.kinds, self.uv = [], [], [], []

    def face(self, points, slot, uv=None):
        a, b, c, d = map(Vector, points)
        normal = (b-a).cross(c-a).normalized()
        assert normal.length > .99 and normal.dot((c-a).cross(d-a)) > 1e-9
        self.faces.append(tuple(range(len(self.points), len(self.points)+4)))
        self.kinds.append(slot)
        # Choose an orthonormal metre basis on returns, cylinder faces and folds.
        tangent = Vector((0, 1, 0) if abs(normal.y)<.95 else (0, 0, -1)).cross(normal).normalized()
        up = normal.cross(tangent)
        material = MATERIALS[slot]
        scale = SOURCES[material]["span_m"][0] if material else 1
        for i, p in enumerate((a,b,c,d)):
            self.points.append((p.x, -p.z, p.y))
            self.uv.append(uv[i] if uv else (p.dot(tangent)/scale, p.dot(up)/scale))

    def extrusion(self, width, section, slot):
        for (y,z), (ny,nz) in zip(section,section[1:]):
            self.face([(-width,y,z),(-width,ny,nz),(width,ny,nz),(width,y,z)],slot)

    def object(self, materials=None):
        mesh = bpy.data.meshes.new(self.name)
        # Weld geometric vertices but keep the hard normals and UV seams per loop.
        table = dict.fromkeys(self.points)
        remap = {p:index for index,p in enumerate(table)}
        faces = [tuple(remap[self.points[i]] for i in f) for f in self.faces]
        mesh.from_pydata(list(table), [], faces)
        layer = mesh.uv_layers.new(name="Surface", do_init=False)
        layer.data.foreach_set("uv", [n for pair in self.uv for n in pair])
        tags = mesh.uv_layers.new(name="Finish", do_init=False)
        tags.data.foreach_set("uv", [n for slot in self.kinds for _ in range(4) for n in (slot,0.)])
        mesh.uv_layers.active_index = 0
        mesh.uv_layers[0].active_render = True
        if materials:
            slots = sorted(set(self.kinds))
            for slot in slots:
                mesh.materials.append(materials[slot])
            for poly, slot in zip(mesh.polygons, self.kinds):
                poly.material_index = slots.index(slot)
        assert not mesh.validate(verbose=True)
        mesh.update()
        obj = bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def reveal(profile):
    """Stepped return, rebate, timber bead, gasket and folded sill on a 2.2 m opening."""
    m = Part("Reveal")
    steps = [
        (1.208,.965,-.018,CASING),
        (1.208,.965,.115,CASING),
        (1.182,.939,.154,CASING),
        (1.108,.865,.154,CASING),
        (1.085,.842,.128,CASING),
        (1.085,.842,.061,CASING),
        (1.034,.791,.061,WOOD),
        (1.021,.778,.039,SEAL),
        (1.021,.778,-.009,SEAL),
    ]
    keep = {"mobile":[0,1,3,5,6,8], "mobile_far":[0,3,8], "pc":list(range(len(steps)))}
    prev = None
    for ix in keep[profile]:
        w,h,z,slot = steps[ix]
        ring = [(-w,CENTRE-h,z),(w,CENTRE-h,z),(w,CENTRE+h,z),(-w,CENTRE+h,z)]
        if prev:
            for k in (1,2,3):  # leave the bottom open for the sill
                j = (k+1)%4
                m.face([prev[k],prev[j],ring[j],ring[k]],slot)
        prev = ring
    section = [(.834,-.014),(.834,.067),(.804,.086),(.741,.091),
               (.695,.355),(.664,.38),(.603,.368),(.583,.33),(.629,.314),(.694,-.022)]
    keep = {"pc":list(range(10)), "mobile":[0,2,4,6,9], "mobile_far":[0,4,9]}
    m.extrusion(1.226,[section[i] for i in keep[profile]],STEEL)
    return m


def shoe(profile):
    """Swaged outlet. A mitred bend directs runoff outwards from the plinth."""
    m = Part("Scupper")
    sides = {"pc":10, "mobile":7, "mobile_far":5}[profile]
    rings = [(.92,.19,.082,0),(.858,.19,.082,0),(.845,.19,.103,0),
             (.778,.19,.103,0),(.766,.19,.082,0),(.586,.19,.082,0),
             (.514,.208,.082,.42),(.427,.28,.082,.87),(.34,.405,.082,.99),
             (.334,.416,.095,.99),(.313,.449,.095,.99),(.313,.449,.075,.99)]
    keep = {"pc":list(range(12)), "mobile":[0,2,3,5,6,8,10,11], "mobile_far":[0,5,10]}
    previous = None
    for ix in keep[profile]:
        y,z,r,a = rings[ix]
        circle = []
        for j in range(sides):
            theta = 2*math.pi*j/sides
            arc = r*math.sin(theta)
            circle.append((r*math.cos(theta),y+arc*math.sin(a),z+arc*math.cos(a)))
        if previous:
            for k in range(sides):
                j = (k+1)%sides
                m.face([previous[k],previous[j],circle[j],circle[k]],STEEL)
        previous = circle
    return m


def cassette(profile):
    """Folded parapet with returned sides. Side connections terminate in the wall."""
    m = Part("Parapet")
    ring = [(-1.36,-.013),(-1.36,1.107),(-1.328,1.176),(-1.252,1.212),
            (1.252,1.212),(1.328,1.176),(1.36,1.107),(1.36,-.013)]
    keep = {"pc":list(range(8)), "mobile":[0,1,3,4,6,7], "mobile_far":[0,3,4,7]}
    coords = [ring[i] for i in keep[profile]]
    lengths = [(.177,1.023,DECK),(1.023,1.087,STEEL),(.123,.177,STEEL)]
    for low,high,slot in lengths:
        for (x,z),(nx,nz) in zip(coords,coords[1:]):
            m.face([(x,low,z),(nx,low,nz),(nx,high,nz),(x,high,z)],slot)
            if slot==DECK and profile!="mobile_far":
                lip = 1.087  # fold behind the upper edge of the zinc strip
                m.face([(nx*.975,low,nz-.039),(x*.975,low,z-.039),
                        (x*.975,lip,z-.039),(nx*.975,lip,nz-.039)],STEEL)
                m.face([(x,lip,z),(nx,lip,nz),(nx*.975,lip,nz-.039),
                        (x*.975,lip,z-.039)],STEEL)
    m.extrusion(1.327,[(1.077,1.164),(1.092,1.251),(1.018,1.251)],STEEL)
    return m


def bake():
    """Bake four real ambient occlusion fields on separately unwrapped receivers."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.render.bake.margin = 16
    scene.world = bpy.data.worlds.new("Courtyard")
    if hasattr(scene.world, "light_settings"):
        scene.world.light_settings.distance = 1.15
    receiver = Part("WallReceiver")
    for i in range(4):
        x = 12*i
        unit = reveal("pc").object()
        unit.location.x = x
        # Four distinct configurations in the order used by the wall shader.
        if i==1:
            cassette("pc").object().location = (x,0,0)
        if i==2:
            for s in [-1,1]:
                bpy.ops.mesh.primitive_cube_add(size=1, location=(x+s*1.657,-.226,1.575))
                bpy.context.object.dimensions = (.44,.68,3.15)
        if i==3:
            bpy.ops.mesh.primitive_cube_add(size=1, location=(x,-.49,2.71))
            bpy.context.object.dimensions = (3.21,1.42,.21)
        w,h = BAY
        verts = [(x-w/2,0,0),(x+w/2,0,0),(x+w/2,h,0),(x-w/2,h,0)]
        uv = [((i%2+.03125+u*.9375)*.5,(1-i//2+.03125+v*.9375)*.5)
              for u,v in ((0,0),(1,0),(1,1),(0,1))]
        receiver.face(verts,CASING,uv)
    wall = receiver.object()
    bpy.ops.object.select_all(action="DESELECT")
    wall.select_set(True)
    bpy.context.view_layer.objects.active = wall
    mat = bpy.data.materials.new("AO receiver")
    mat.use_nodes = True
    wall.data.materials.append(mat)
    image = bpy.data.images.new("JoineryAO",width=1024,height=1024,alpha=False)
    image.colorspace_settings.name = "Non-Color"
    nodes = mat.node_tree.nodes
    target = nodes.new("ShaderNodeTexImage")
    target.image = image
    nodes.active = target
    assert bpy.ops.object.bake(type="AO",use_clear=True,margin=16)=={"FINISHED"}
    image.filepath_raw = str(OUT / "bay_ao.png")
    image.file_format = "PNG"
    image.save()
    print("FACADE_AO_BAKE",scene.cycles.device,scene.cycles.samples,tuple(image.size),flush=True)


def save(profile):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    materials = {slot:pbr(slot) for slot in MATERIALS}
    for make, offset in ((reveal,0),(shoe,2.18),(cassette,4.75)):
        obj = make(profile).object(materials)
        # Separate the modules for GLB review. Each mesh origin remains the snap point.
        obj.location.x = offset
        print(profile,obj.name,len(obj.data.polygons)*2,"triangles",tuple(obj.dimensions),flush=True)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / (profile+".blend")),compress=True)


assert bpy.app.version[:3]==(5,3,1)
for level in ("mobile","pc","mobile_far"):
    save(level)
bake()
