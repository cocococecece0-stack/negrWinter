"""Blender in metres. +Z towards the reader, +Y up in game space."""
import math
from pathlib import Path
import sys
import bpy
import bmesh
from mathutils.bvhtree import BVHTree
from mathutils import Vector, Matrix

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'morozov_props'))
from geometry import Part, Z, X
sys.path.insert(0, str(Path(__file__).resolve().parent))
from casework import hutch, shutter, pigeonholes, mailbox, swivel

out = Path(sys.argv[-1])
wood = (0,'cb9160')
oak = (0,'945f44')
iron = (1,'524742')
gold = (1,'edb765')
bone = (2,'e4d7b4')
linen = (4,'c08256')
bulb = (5,'ffdfa0')
body = [(1,'688588'),(2,'d1b996'),(0,'af503a'),(0,'754b40')]


def bench(i, tier):
    p = Part(['Bureau','Concierge','Lacquer','Scriptorium'][i],tier)
    paint = body[i]
    trim = iron if i==0 else gold
    top = [wood,bone,paint,oak][i]
    p.stock((0,.812,0),(1.96,.076,.8),top,.016)
    p.stock((0,.764,0),(1.89,.02,.746),trim,.006)
    # The carcass has a real cavity, an open front and a pair of runners.
    p.stock((0,.642,-.35),(1.8,.222,.048),paint,.006)
    for s in (-1,1):
        p.stock((s*.586,.643,0),(.032,.222,.68),paint,.004)
        p.stock((s*.549,.553,0),(.049,.033,.674),trim,.003)
        p.stock((s*.744,.637,.324),(.276,.215,.049),paint,.008)
        p.stock((s*.744,.637,.351),(.222,.161,.015),oak if i!=1 else iron,.006)
        x = s*.81
        if i==0:
            p.stock((x,.407,0),(.133,.693,.65),paint,.009)
            p.stock((x,.034,0),(.162,.068,.692),iron,.009)
            if not p.far:
                for j in range(5):
                    p.stock((x,.174+j*.043,.328),(.091,.016,.009),iron,.003)
        elif i==1:
            p.turn((x,0,0),[(0,.117,.34),(.058,.117,.34),(.095,.076,.28),
                (.48,.056,.245),(.678,.093,.31),(.754,.093,.31)],paint,p.steps(12,24))
            for y in (.069,.491):
                p.stock((x,y,0),(.153,.024,.554),trim,.009)
        else:
            for z in (-.278,.278):
                if i==2:
                    p.beam((x*1.067,.064,z),(x,.754,z),.092,.092,paint,.009)
                    p.stock((x*1.067,.04,z),(.126,.08,.123),trim,.012)
                    p.beam((x,.398,z),(x*.615,.749,z),.054,.06,paint,.009)
                else:
                    p.turn((x,0,z),[(0,.083),(.064,.084),(.095,.057),(.16,.053),
                        (.19,.078),(.225,.078),(.247,.042),(.39,.056),(.47,.083),
                        (.507,.067),(.53,.086),(.754,.086)],paint,p.steps(9,14))
                    p.turn((x,.2,z),[(0,.082),(.023,.082)],trim,8)
            p.stock((x,.171,0),(.074,.076,.58),paint,.007)
            if i==2:
                p.stock((s*.942,.87,0),(.068,.045,.8),paint,.009)
            else:
                p.stock((x,.516,0),(.17,.09,.735),oak,.009)
    if i in (2,3): p.stock((0,.194,-.19),(1.65,.103,.072),paint,.009)
    # Fitted textile blotter with a stitched edge and a pen on its return.
    p.stock((-.237,.854,.028),(.92,.008,.548),linen,.003)
    if not p.far:
        for z in (-.224,.277):
            p.stock((-.237,.8585,z),(.892,.001,.003),bone)
        p.turn((.283,.86,.196),[(0,.002),(.021,.009),(.154,.009),(.164,.006)],
               [gold,iron,gold],9,-Z)
    return p


def drawer(tier):
    p = Part("Slide",tier)
    p.stock((0,.589,.054),(1.124,.029,.531),oak,.005)
    p.stock((0,.65,-.198),(1.12,.105,.024),wood,.005)
    for s in (-1,1):
        p.stock((s*.542,.653,.063),(.036,.11,.5),wood,.004)
    p.stock((0,.64,.326),(1.131,.202,.048),wood,.009)
    p.stock((0,.64,.356),(1.062,.147,.014),oak,.006)
    for s in (-1,1):
        x = s*.349
        p.pipe([(x-.081,.64,.361),(x-.081,.64,.39),(x-.064,.64,.409),
                (x+.064,.64,.409),(x+.081,.64,.39),(x+.081,.64,.361)],.009,gold)
        if not p.far:
            for j in (-1,1):
                p.turn((x+j*.081,.64,.36),[(0,.025),(.01,.025),(.014,.015)],gold,10,Z)
        p.stock((s*.261,.612,.084),(.227,.016,.301),bone,.003,Matrix.Rotation(.06*s,3,'Y'))
        p.stock((s*.261,.624,.084),(.227,.008,.046),linen)
    p.turn((0,.64,.36),[(0,.037),(.01,.037),(.017,.031)],gold,12,Z)
    p.stock((0,.638,.378),(.009,.032,.004),iron)
    return p


def lamp(i,tier):
    p = Part(['Task','Opal','Lantern','Votive'][i],tier)
    n = p.steps(16,28,8)
    rim = gold if i else iron
    p.turn((0,0,0),[(0,.113),(.015,.115),(.037,.096),(.044,.055),(.063,.026)],rim,n)
    if i==0:
        p.pipe([(0,.059,0),(0,.24,-.079),(0,.388,-.08),(0,.477,-.019),(0,.49,.07)],.017,iron)
        p.turn((0,.329,.07),[(0,.118),(.018,.123),(.108,.067),(.119,.038),(.169,.033)],body[0],n)
        p.turn((0,.309,.07),[(0,.035),(.022,.076)],bulb,n)
    else:
        p.turn((0,.055,0),[(0,.028),(.067,.038),(.093,.019),(.184,.016),(.2,.069)],rim,n)
        rings = [[(0,.041),(.036,.108),(.125,.139),(.207,.115),(.254,.038)],
                 [(0,.084),(.021,.105),(.262,.105),(.283,.084)],
                 [(0,.052),(.08,.059),(.156,.042),(.197,.012)]][i-1]
        p.turn((0,.255,0),rings,bulb,n if i!=2 else 8)
        if i!=3:
            p.turn((0,.255+rings[-1][0],0),[(0,.055 if i==1 else .128),(.027,.024),(.059,.012)],rim,n)
        if i==2:
            for j in range(8):
                a = math.pi*j/4
                p.stock((.101*math.cos(a),.395,.101*math.sin(a)),(.011,.289,.011),oak)
            for y in (.251,.516): p.turn((0,y,0),[(0,.115),(.02,.115)],body[2],8)
    return p


def finish(p, collection):
    ob = p.finish()
    mesh = ob.data
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices],[list(f.vertices) for f in mesh.polygons])
    uv = mesh.uv_layers.new(name="Surface",do_init=False)
    col = mesh.color_attributes.new(name="Col",type="BYTE_COLOR",domain="CORNER")
    for f,(k,rgb) in zip(mesh.polygons,p.keys):
        n = f.normal
        u = n.orthogonal().normalized()
        v = n.cross(u)
        for idx in f.loop_indices:
            point = mesh.vertices[mesh.loops[idx].vertex_index].co.lerp(f.center,.037)
            ao = 1.
            if not p.far:
                for d in (n,n+u,n-u,n+v,n-v):
                    hit = tree.ray_cast(point+n*.0006,d.normalized(),.107)[3]
                    if hit is not None: ao -= .103*(1-hit/.107)
            col.data[idx].color_srgb = (*(int(rgb[j:j+2],16)/255 for j in (0,2,4)),ao)
            # Opaque GLB strips vertex alpha. Preserve AO in the second UV.
            uv.data[idx].uv = (k,(1.-ao)*.5)
        f.use_smooth = True
    mesh.uv_layers.active_index = 0
    mesh.uv_layers[0].active_render = True
    mesh.materials.clear()
    mesh.materials.append(mat)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
    bm.to_mesh(mesh)
    bm.free()
    mesh.set_sharp_from_angle(angle=math.radians(36))
    modifier = ob.modifiers.new('Edge weights','WEIGHTED_NORMAL')
    modifier.keep_sharp = True
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    collection.objects.link(ob)
    bpy.context.scene.collection.objects.unlink(ob)


for tier in (('mobile','pc','mobile_far') if __name__ == '__main__' else ()):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    low = bpy.data.collections.new('LOW')
    scene.collection.children.link(low)
    mat = bpy.data.materials.new('Joinery')
    mat.use_nodes = True
    t = mat.node_tree
    attr = t.nodes.new('ShaderNodeVertexColor')
    attr.layer_name = 'Col'
    t.links.new(attr.outputs['Color'],t.nodes.get('Principled BSDF').inputs['Base Color'])
    finish(drawer(tier),low)
    finish(shutter(tier),low)
    finish(pigeonholes(tier),low)
    finish(mailbox(tier),low)
    finish(swivel(tier),low)
    for i in range(4):
        finish(hutch(bench(i,tier),i,tier),low)
        finish(lamp(i,tier),low)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(tier+'.blend')))
