"""Xinhai architectural joinery. Original meshes authored in metres.
Working axes X across / Y up / Z toward the street, then Blender Z up.
Use cloud.sh run .../kit.py -- /tmp/kit.blend mobile|pc|mobile_far
"""
from math import cos, sin, tau, pi
from pathlib import Path
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--")+1:]
out, profile = Path(args[0]).resolve(), args[1]
far, pc = profile == "mobile_far", profile == "pc"
assert profile in ("mobile_far", "mobile", "pc")
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1
# (finish, base colour, palette substitution)
STONE = (0, "b3aa93", 0)
BASE = (0, "625d53", 0)
IRON = (1, "353e41", 0)
PANE = (2, "314247", 0)
RED = (7, "89392b", 1)
LACQUER = (7, "552d23", 0)
ROOF = (27, "405f60", 0)
JADE = (28, "285652", 2)
IVORY = (28, "d2c7af", 0)
LOTUS = (30, "97412b", 1)
BRONZE = (31, "b98848", 0)
INK = (31, "57422c", 0)
V = Vector


def axes(p):
    return (p[0],-p[2],p[1])


class Module:
    def __init__(self):
        self.vertices, self.faces, self.uv, self.spec = [], [], [], []
        self.lookup = {}

    def vertex(self,p):
        key = tuple(round(t,6) for t in axes(p))
        if key not in self.lookup:
            self.lookup[key] = len(self.vertices)
            self.vertices.append(key)
        return self.lookup[key]

    def face(self, points, spec, uv=None):
        face = [self.vertex(p) for p in points]
        assert len(set(face)) == len(face)
        self.faces.append(face)
        self.spec.append(spec)
        self.uv.append(uv)

    def emit(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        assert not mesh.validate()
        mesh.update()
        tree = BVHTree.FromPolygons(self.vertices,self.faces)
        mesh.uv_layers.new(name="Metres")
        mesh.uv_layers.new(name="Finish")
        metre, finish = mesh.uv_layers
        colours = mesh.color_attributes.new(name="Col",type="BYTE_COLOR",domain="CORNER")
        for i, f in enumerate(mesh.polygons):
            assert f.area > 1.e-8, (name,i)
            kind, tone, role = self.spec[i]
            base = [int(tone[j:j+2],16)/255 for j in (0,2,4)]
            n = f.normal.copy()
            t = (V((0,1,0)) if abs(n.z)>.94 else V((0,0,1))).cross(n).normalized()
            b = n.cross(t)
            for j, li in enumerate(f.loop_indices):
                p = mesh.vertices[mesh.loops[li].vertex_index].co
                coord = self.uv[i][j] if self.uv[i] else (p.dot(t),p.dot(b))
                metre.data[li].uv = coord
                # glTF flips the second coordinate of both TEXCOORD sets.
                finish.data[li].uv = (kind/64,1.-role/8)
                cavity = 1.
                if not far:
                    origin = p.lerp(f.center,.058)+n*.001
                    for ray in [n, n+1.8*t, n-1.8*t, n+1.8*b, n-1.8*b]:
                        hit = tree.ray_cast(origin,ray.normalized(),.19)[3]
                        if hit is not None: cavity -= .112*(1.-hit/.19)
                colours.data[li].color_srgb = (*base,cavity)
        obj = bpy.data.objects.new(name,mesh)
        scene.collection.objects.link(obj)
        obj.select_set(True)
        mesh.materials.append(mat)
        print("MODULE",name,len(mesh.vertices),sum(len(f.vertices)-2 for f in mesh.polygons))
        self.__init__()

    def post(self, x, z, levels, sides, spec, rotation=0.):
        # Lathed collars and bases. Closed ledges on the visible side only.
        for i in range(sides):
            a,b = (i+rotation)*tau/sides,(i+1+rotation)*tau/sides
            def at(angle,h,r):
                return x+r*sin(angle),h,z+r*cos(angle)
            for (y0,r0),(y1,r1) in zip(levels,levels[1:]):
                a0,b0,a1,b1 = at(a,y0,r0),at(b,y0,r0),at(a,y1,r1),at(b,y1,r1)
                self.face([a0,b0,b1,a1],spec,[(a*r0,y0),(b*r0,y0),(b*r1,y1),(a*r1,y1)])

    def band(self, path, width, depth, spec, rounded=False):
        # Sweep a rebated moulding along an arbitrary polyline in elevation.
        points = [V(p) for p in path]
        sections = []
        length = 0.
        bevel = min(.012, width*.21, depth*.46) if rounded and not far else 0.
        hw = width*.5
        shape = [(-hw,-depth),(-hw,-bevel)]
        if bevel: shape.extend([(-hw+bevel,0.),(hw-bevel,0.)])
        shape.extend([(hw,-bevel),(hw,-depth)])
        if far: shape = [(-hw,0.),(hw,0.)]
        for i,p in enumerate(points):
            delta = points[min(i+1,len(points)-1)]-points[max(0,i-1)]
            axis = V((-delta.y,delta.x,0)).normalized()
            if i: length += (points[i]-points[i-1]).length
            sections.append(([p+axis*s+V((0,0,z)) for s,z in shape],length))
        for (a,u),(b,v) in zip(sections,sections[1:]):
            t = 0.
            for j in range(len(shape)-1):
                t1 = t+(a[j+1]-a[j]).length
                self.face([a[j],b[j],b[j+1],a[j+1]],spec,[(u,t),(v,t),(v,t1),(u,t1)])
                t = t1

    def field(self,x,y,z,w,h,spec):
        self.face([(x-w*.5,y-h*.5,z),(x+w*.5,y-h*.5,z),
                   (x+w*.5,y+h*.5,z),(x-w*.5,y+h*.5,z)],spec,
                  [(0.,0.),(1.,0.),(1.,1.),(0.,1.)] if spec==LOTUS else None)


mat = bpy.data.materials.new("Xinhai joinery")
mat.use_nodes = True
node = mat.node_tree.nodes.new("ShaderNodeVertexColor")
node.layer_name = "Col"
bsdf = mat.node_tree.nodes.get("Principled BSDF")
mat.node_tree.links.new(node.outputs["Color"],bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = .46
m = Module()

# Front colonnade. The plinth and shaft fit the existing 310 x 400 mm
# collision. Splayed corbels meet the underside of the 4.64 m timber lintel.
n = 6 if far else (16 if pc else 10)
m.post(0,0,[(0,.194),(.41,.182),(.55,.139)] if far else
       [(0,.194),(.078,.194),(.097,.172),(.32,.158),(.37,.177),(.45,.177),(.512,.144),(.56,.14)],
       8 if not far else 4,BASE,.5)
m.post(0,0,[(.535,.134),(4.41,.115)],n,RED)
if not far:
    for y in [.52,3.805,4.238]:
        m.post(0,0,[(y,.133),(y+.012,.146),(y+.069,.146),(y+.078,.133)],n,BRONZE)
    if pc:
        for y in [.575,3.78,4.323]:
            m.post(0,0,[(y,.132),(y+.013,.141),(y+.02,.132)],n,INK)
for direction in [-1,1]:
    path = [(.046,3.88),(.24,4.03),(.296,4.21),(.54,4.295),(.72,4.56)]
    if far: path = [path[0],path[-1]]
    m.band([(direction*x,y,.088) for x,y in path],.169,.18,LACQUER,pc)
    if not far:
        m.band([(direction*x,y,.094) for x,y in path],.023,.016,BRONZE)
m.band([(-.76,4.522,.162),(-.68,4.474,.162),(.68,4.474,.162),(.76,4.522,.162)],.149,.323,JADE,pc)
if not far:
    m.field(0,4.317,.172,.286,.286,LOTUS)
    if pc:
        for x in [-.457,.457]:
            m.field(x,4.459,.168,.113,.113,LOTUS)
m.emit("Pier")

# Three concentric archivolts. Radial fanlight stiles have an actual rebate.
n = 8 if far else (28 if pc else 16)
def arch(rx,ry,z):
    return [(rx*cos(pi*i/n),2.64+ry*sin(pi*i/n),z) for i in range(n+1)]

m.band(arch(1.95,.792,.597),.169,.256,STONE,not far)
if not far:
    m.band(arch(1.817,.681,.531),.073,.108,LACQUER,pc)
    m.band(arch(1.945,.796,.608),.034,.026,BRONZE)
    for j in range(1,10):
        a = pi*j/10.
        m.band([(r*cos(a),2.639+h*sin(a),.482) for r,h in [(.31,.146),(1.822,.69)]],
               .041,.046,INK)
    m.band(arch(.32,.153,.494),.056,.04,BRONZE)
    if pc:
        for j in range(1,14):
            a = pi*j/14.
            m.band([(r*cos(a),2.64+h*sin(a),.602) for r,h in [(1.86,.712),(2.03,.872)]],
                   .008,.017,BASE)
m.band([(-2.04,2.621,.489),(2.04,2.621,.489)],.102,.15,LACQUER,pc)
m.emit("Fanlight")

# Traditional four-leaf transom. Closed lattice paths sit above the glass.
for y in [2.716,3.41]:
    m.band([(-2.05,y,.539),(2.05,y,.539)],.094,.183,RED,pc)
for i in range(5):
    x = (i-2)*1.012
    m.band([(x,2.718,.554),(x,3.418,.554)],.084,.167,LACQUER,pc)
    if i==4 or far: continue
    left = x+.506
    for s in [-1,1]:
        points = [(-.435,.147),(-.27,.147),(-.27,-.097),(-.117,-.097),(-.117,.293)]
        if not pc: points = [(-.432,.146),(-.172,.146),(-.172,-.294)]
        m.band([(left+s*dx,3.065+s*dy,.476) for dx,dy in points],.048,.039,RED)
        if pc:
            points = [(.431,-.007),(.321,-.007),(.321,-.195),(.045,-.195),(.045,-.298)]
            m.band([(left+s*dx,3.065+s*dy,.467) for dx,dy in points],.027,.032,INK)
    m.band([(left,2.752,.451),(left,3.377,.451)],.053,.065,LACQUER)
    m.field(left,3.064,.475,.214,.214,LOTUS)
m.emit("Lattice")

# Single folding entrance leaf. Hinges and ring pull on the meeting stile.
m.field(0,.522,.436,.908,.856,RED)
for s in [-1,1]:
    x = .418*s
    m.band([(x,.061,.495),(x,2.601,.495)],.106,.186,RED,not far)
for y in [.107,.926,2.558]:
    m.band([(-.421,y,.51),(.421,y,.51)],.105,.169,LACQUER,not far)
if not far:
    m.field(0,.527,.44,.619,.619,LOTUS)
    for side in [-1.,1.]:
        m.band([(.32*side,.214,.474),(.32*side,.842,.474)],.032,.039,INK)
        m.band([(-.311,.526+.32*side,.474),(.311,.526+.32*side,.474)],.032,.039,INK)
    m.band([(0,.95,.456),(0,2.53,.456)],.046,.093,BRONZE)
    for y in [1.99,2.346]:
        m.band([(-.39,y,.458),(.39,y,.458)],.051,.065,LACQUER)
    m.band([(-.407,1.061,.531),(-.407,1.367,.531)],.067,.044,INK,pc)
    n = 20 if pc else 9
    ring = [(-.407+.067*cos(tau*i/n),1.177+.088*sin(tau*i/n),.582) for i in range(n+1)]
    m.band(ring,.022,.025,BRONZE,pc)
    m.band([(-.438,1.254,.597),(-.375,1.254,.597)],.049,.082,BRONZE,pc)
    if pc:
        for y in [.257,1.84,2.394]:
            m.post(.463,.512,[(y,.016),(y+.027,.027),(y+.141,.027),(y+.166,.016)],8,INK)
m.emit("Door")

# Longitudinal section through an apron roof. The water courses have real
# upturned clay covers and visible round ends on a swept, double-sided shell.
n = 1 if far else (6 if pc else 3)
def roof(x,t,dh=0.):
    return (x,4.794+.668*(1.-t)**2+.098*t**5+dh,.074+2.05*t)

for i in range(n):
    t, u = i/n,(i+1)/n
    m.face([roof(-2.15,t),roof(-2.15,u),roof(2.15,u),roof(2.15,t)],ROOF,
           [(-2.15,-2.2*t),(-2.15,-2.2*u),(2.15,-2.2*u),(2.15,-2.2*t)])
    m.face([roof(2.15,t,-.134),roof(2.15,u,-.134),roof(-2.15,u,-.134),roof(-2.15,t,-.134)],
           LACQUER,[(2.15,-2.2*t),(2.15,-2.2*u),(-2.15,-2.2*u),(-2.15,-2.2*t)])
    for x in [-2.149,2.149]:
        edge = [roof(x,t),roof(x,u),roof(x,u,-.134),roof(x,t,-.134)]
        m.face(edge if x>0 else edge[::-1],JADE)
m.band([(-2.15,4.815,2.125),(2.15,4.815,2.125)],.166,.127,JADE,pc)
m.band([(-2.15,4.68,1.6),(2.15,4.68,1.6)],.206,.286,LACQUER,pc)
if not far:
    m.band([(-2.15,4.753,2.14),(2.15,4.753,2.14)],.032,.035,BRONZE)
    r = .068
    sides = 7 if pc else 3
    for j in range(15):
        x = (j-7)*4.3/15
        for step in range(sides):
            a,b = step*pi/sides,(step+1)*pi/sides
            def cap(angle, t):
                return roof(x+r*cos(angle),t,r*sin(angle)+.008)
            for i in range(n):
                t,u = i/n,(i+1)/n
                m.face([cap(b,t),cap(b,u),cap(a,u),cap(a,t)], JADE,
                       [(b*r,t*2.2),(b*r,u*2.2),(a*r,u*2.2),(a*r,t*2.2)])
            m.face([cap(a,1),cap(b,1),(x,4.889,2.124)],JADE)
        if pc:
            for step in range(12):
                a,b = step*tau/12,(step+1)*tau/12
                def end(angle, r, z):
                    return (x+r*cos(angle),4.89+r*sin(angle),z)
                m.face([end(a,.078,2.124),end(b,.078,2.124),end(b,.062,2.156),end(a,.062,2.156)],ROOF)
                m.face([end(a,.062,2.156),end(b,.062,2.156),(x,4.89,2.156)],JADE)
            m.field(x,4.89,2.159,.082,.082,LOTUS)
        if j%2==1:
            m.field(x,4.67,1.606,.156,.156,LOTUS)
m.emit("Eave")

# Segmented handrail and continuous bronze apron. Fixed length, finished
# returns. Wraps the original depth of the balcony without scaling the sill.
m.band([(-2.847,1.35,.76),(2.847,1.35,.76)],.084,.157,BRONZE,pc)
m.band([(-2.847,.199,.822),(2.847,.199,.822)],.152,.115,IRON,not far)
if not far:
    for i in range(7):
        x = (i-3)*.94
        m.band([(x,.171,.794),(x,1.35,.794)],.046,.147,IRON,pc)
        if i==6: continue
        if pc:
            m.band([(x+.03,1.116,.789),(x+.914,1.116,.789)],.047,.07,INK)
            m.band([(x+.21,1.128,.779),(x+.21,.84,.779),(x+.73,.84,.779),(x+.73,1.128,.779)],
                   .033,.042,INK)
        m.band([(x+.47,.247,.748),(x+.47,1.362,.748)],.039,.056,INK)
        m.field(x+.47,1.164,.763,.231,.231,LOTUS)
m.emit("Balustrade")

out.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(out),compress=True)
