"""Severny, original modular elevations. cloud.sh run north_block.py -- OUT"""
import sys
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector

out = Path(sys.argv[sys.argv.index("--") + 1])
out.mkdir(exist_ok=True, parents=True)
# Metres in facade space, X along street, Y up, Z toward pavement.
PANEL, SEAL, FRAME, ZINC, ENAMEL, GLASS, LIT, SNOW, LAMP, BRICK, RENDER = range(11)


class Shell:
    def __init__(self, name):
        self.name = name
        self.verts, self.faces, self.uv, self.codes = [], [], [], []

    def face(self, points, finish, shade=1.):
        n = len(self.verts)
        self.faces.append(tuple(range(n, n+len(points))))
        a, b, c = map(Vector, points[:3])
        axis = max(range(3), key=lambda i: abs((b-a).cross(c-a)[i]))
        # Planar UV in metres. Keep grain continuous across wall returns.
        for x, y, z in points:
            self.verts.append((x, -z, y))
            self.uv.append(((z if axis == 0 else x), (-z if axis == 1 else y)))
            self.codes.append((finish, 1.-shade))

    def part(self, x, y, z, w, h, d, finish, shade=1., sides="flrtb"):
        pts = [(x+i*w*.5, y+j*h*.5, z+k*d*.5)
               for k in (1,-1) for j in (-1,1) for i in (-1,1)]
        for label, ids in zip("flrtba", ((0,1,3,2),(4,0,2,6),(1,5,7,3),
                                         (2,3,7,6),(4,5,1,0),(5,4,6,7))):
            if label in sides:
                self.face([pts[i] for i in ids], finish, shade*(.67 if label=="b" else 1.))

    def pipe(self, start, end, radius, finish=ZINC):
        a, b = Vector(start), Vector(end)
        axis = (b-a).normalized()
        u = axis.cross(Vector((1,0,0))).normalized()
        v = axis.cross(u)
        count = 10 if pc else 6
        offsets = [radius*(u*math.cos(i*math.tau/count)+v*math.sin(i*math.tau/count))
                   for i in range(count)]
        for i, q in enumerate(offsets):
            p = offsets[i-1]
            self.face([a+p,a+q,b+q,b+p], finish)

    def finish(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.verts, [], self.faces)
        for name, src in (("Metres", self.uv), ("Finish", self.codes)):
            layer = mesh.uv_layers.new(name=name, do_init=False)
            layer.data.foreach_set("uv", [v for pair in src for v in pair])
        mesh.uv_layers.active_index = 0
        mesh.update()
        bpy.context.collection.objects.link(bpy.data.objects.new(self.name, mesh))


def entrance(m):
    p = m.part
    p(0,1.36,.14,1.92,2.56,.17,ZINC)
    for s in (-1,1):
        x = s*.42
        p(x,1.43,.237,.807,2.03,.04,ENAMEL)
        p(x,1.76,.27,.55,.62,.033,GLASS)
        if not far:
            p(x,.86,.28,.66,.65,.028,ZINC,.73)
            p(x,1.76,.302,.038,.63,.027,FRAME)
            p(.12*s,1.34,.32,.04,.37,.14,ZINC)
            p(1.12*s,1.48,.43,.23,2.82,.84,RENDER,.82)
            m.pipe((s*1.09,.37,1.74),(s*1.09,1.21,1.74),.032)
            m.pipe((s*1.09,1.21,1.74),(s*1.09,1.32,.78),.034)
    p(0,2.72,.95,2.85,.19,1.91,PANEL)
    p(0,2.85,.96,2.88,.08,1.94,SNOW)
    p(0,2.61,1.26,.67,.065,.19,LAMP)
    for j in range(3):
        p(0,.065+j*.13,.97-j*.15,2.41,.13,1.97-j*.30,PANEL,.63)
    if not far:
        p(-.765,1.49,.29,.148,.245,.09,ZINC)
        p(-.765,1.55,.342,.1,.047,.02,LAMP)
        for i in range(4):
            p(-.765,1.49-i*.026,.34,.073,.01,.012,FRAME)
        p(1.63,1.78,.34,.69,.91,.056,ZINC)
        for i in range(3):
            p(1.43+i*.19,1.92-.09*i,.373,.166,.32,.016,FRAME,.84-.17*i)


def balcony(m, x, y, closed, tone):
    p = m.part
    p(x,y+.16,.84,2.77,.17,1.47,PANEL,.82)
    p(x,y+.68,1.49,2.68,.92,.09,tone,.81)
    top = 2.67 if closed else 1.19
    if closed:
        p(x,y+1.89,1.46,2.65,1.49,.06,GLASS,1.14)
    for s in (-1,1):
        p(x+s*1.31,y+.68,.87,.073,.94,1.27,tone,.85,"flrta")
        if closed:
            p(x+s*1.31,y+1.87,.87,.068,1.54,1.27,GLASS,.86,"flrta")
        if not far:
            p(x+s*1.31,y+top,.88,.086,.079,1.38,FRAME)
    if not far:
        for i in range(5):
            p(x+.653*(i-2),y+top*.5+.1,1.56,.047,top-.2,.052,FRAME)
        if closed:
            p(x,y+1.16,1.55,2.74,.069,.073,FRAME)
    p(x,y+top,1.53,2.8,.084,.18,ZINC)
    p(x,y+top+.073,1.53,2.8,.063,.21,SNOW)


def block(name, length, style):
    m = Shell(name)
    p = m.part
    rng = random.Random(764+style)
    pitch = length/7
    p(0,9.45,.033,length,18.9,.042,SEAL,1.,"f")
    for row in range(6):
        y = row*3.15
        for col in range(-3,4):
            x = col*pitch
            tone = rng.uniform(.82,1.08)
            mat = (PANEL,BRICK,RENDER)[style]
            w = pitch-(.027 if not style else .005)
            if not col and not row:
                entrance(m)
                continue
            # Four precast returns around a recessed two-light sash.
            ledge = .85 if col else .38
            h = 1.56 if col else 1.83
            mid = y+ledge+h*.5
            opening = (1.62 if abs(col)!=2 else 1.94) if col else 1.22
            for s in (-1,1):
                p(x+s*(w+opening)*.25,y+1.575,.18,(w-opening)*.5,3.126,.25,mat,tone,"flr")
            p(x,y+ledge*.5,.18,opening,ledge-.024,.25,mat,tone,"ft")
            p(x,y+(3.15+ledge+h)*.5,.18,opening,3.126-ledge-h,.25,mat,tone,"fb")
            lit = rng.random()<(.54 if col else .86)
            p(x,mid,.093,opening,h,.04,LIT if lit else GLASS,rng.uniform(.53,1.15),"f")
            if not far:
                for sign in (-1,1):
                    p(x+sign*(opening-.08)/2,mid,.155,.083,h,.085,FRAME,.92,"flr")
                    p(x,mid+sign*(h-.078)/2,.155,opening-.16,.078,.085,FRAME,.91,"ftb")
                if pc or row<2:
                    p(x+opening*.165,mid+h*.223,.164,opening*.62,.05,.08,FRAME)
                p(x,y+ledge,.237,opening+.063,.055,.30,ZINC)
                p(x,y+ledge+.047,.312,opening,.042,.18,SNOW)
            p(x-opening*.15,mid,.161,.072,h-.08,.082,FRAME)
            if row and abs(col)==2:
                balcony(m,x,y,rng.random()<.52,rng.choice([ENAMEL,FRAME,ZINC]))
            if not row:
                p(x,.27,.311,w,.54,.058,RENDER,.48)
                if not far and abs(col)==1:
                    p(x,.335,.354,.58,.247,.033,SEAL)
                    for k in range(5):
                        p(x,.243+.046*k,.381,.59,.018,.063,ZINC)
    for s in (-1,1):
        x = (length/2-.29)*s
        m.pipe((x,.59,.44),(x,18.9,.44),.079)
        m.pipe((x,.59,.44),(x,.25,.79),.084)
        if not far:
            for n in range(6):
                m.pipe((x,.7+n*3.15,.44),(x,.8+n*3.15,.44),.096)
    p(0,18.76,.37,length,.155,.36,ZINC)
    p(0,18.884,.37,length,.11,.39,SNOW)
    m.finish()


for profile in ("mobile", "mobile_far", "pc"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pc, far = profile=="pc", profile=="mobile_far"
    block("Panel",18.78624,0)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(profile+".blend")))
