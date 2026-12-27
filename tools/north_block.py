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


def entrance(m, style):
    p = m.part
    p(0,1.57,.059,2.44,3.14,.049,RENDER,.79,"f")
    # A folded apron and a drip nose cast a real shadow under the lintel.
    p(0,2.687,1.91,2.86,.125,.046,ENAMEL)
    p(0,1.36,.14,1.92,2.56,.17,ZINC)
    for s in (-1,1):
        x = s*.42
        p(x,1.43,.237,.807,2.03,.04,ENAMEL)
        p(x,1.76,.27,.55,.62,.033,GLASS)
        if not far:
            p(x,.86,.28,.66,.65,.028,ZINC,.73)
            p(x,1.76,.302,.038,.63,.027,FRAME)
            p(.12*s,1.34,.32,.04,.37,.14,ZINC)
            p(1.12*s,1.48,.43,.23,2.82,.84,BRICK if style==1 else RENDER,.82)
            p(1.12*s,.34,.46,.29,.68,.92,ZINC)
            p(1.12*s,2.49,.44,.3,.21,.89,FRAME,.87)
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
        p(1.63,2.24,.38,.75,.035,.16,FRAME)
        for x in (-1.03,1.03):
            p(x,.83,1.07,.046,.97,.046,ZINC)
        for step in range(3):
            p(0,.126+step*.13,1.961-step*.3,2.447,.029,.062,FRAME,.62)
        p(0,2.514,.218,1.89,.155,.118,ENAMEL)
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
    count = [7,5,7][style]
    pitch = length/count
    p(0,9.45,.033,length,18.9,.042,SEAL,1.,"f")
    for row in range(6):
        y = row*3.15
        for col in range(-(count//2),1+count//2):
            x = col*pitch
            tone = rng.uniform(.82,1.08)
            mat = (PANEL,BRICK,RENDER)[style]
            w = pitch-(.027 if not style else .005)
            if not col and not row:
                entrance(m, style)
                continue
            if style==1 and not col:
                # Protruding brick lift core with staggered stair landing lights.
                p(0,y+1.568,.493,2.98,3.135,.95,BRICK,.89)
                p(0,y+.91,.99,1.92,1.05,.054,GLASS)
                for k in range(-2,3):
                    p(k*.47,y+.91,1.04,.059,1.095,.097,FRAME)
                p(0,y+.321,1.06,2.07,.095,.38,SNOW)
                p(0,y+1.51,1.01,2.21,.14,.24,PANEL)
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
            if row and ((not style and abs(col)==2) or (style==1 and col==-1) or (style==2 and col in (-3,1))):
                balcony(m,x,y,style==2 or rng.random()<.52,rng.choice([ENAMEL,FRAME,ZINC]))
            if style==1:
                p(x,y+2.54,.34,opening+.39,.176,.183,BRICK,.57)
                if row==0 or row==5:
                    p(x,y+.56,.334,w,.119,.13,BRICK,.56)
            if style==2 and col in (-2,1):
                p(x-1.57,y+1.56,.542,.18,3.15,1.02,PANEL)
            if not far and (row,col) in ((2,1),(3,-1),(1,2),(4,-3)) and abs(col)!=2:
                # Exterior heat exchanger, folded cover and louvred grille.
                p(x+.72,y+.436,.552,.79,.55,.49,FRAME,.84)
                p(x+.61,y+.446,.808,.51,.415,.034,SEAL)
                for k in range(7):
                    p(x+.61,y+.27+k*.056,.841,.54,.022,.07,ZINC)
                p(x+.73,y+.735,.55,.845,.078,.54,SNOW)
                for a in (.44,1.):
                    p(x+a,y+.125,.528,.066,.071,.56,ZINC)
                m.pipe((x+1.08,y+.324,.593),(x+1.24,y+.11,.39),.043)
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
    if style==2:
        p(0,18.96,.44,length,.27,.84,ENAMEL)
        p(0,19.13,.58,length,.11,1.14,SNOW)
    m.finish()


def shelter():
    # Street side is local +Z. Cap the existing closed wing without
    # occupying any of the console, bench or two passenger openings.
    m = Shell("Shelter")
    p = m.part
    for x in (-2.77,0.,2.77):
        p(x,1.61,2.988,.052,3.21,.064,ZINC)
    for x in (-1.41,1.41):
        p(x,1.53,2.97,2.69,2.97,.078,ENAMEL,.91)
        p(x,1.83,3.04,2.49,1.98,.08,GLASS)
        p(x,2.91,3.074,2.65,.086,.21,FRAME,.8)
        for i in range(3):
            p(x,.33+.137*i,3.05,2.48,.064,.078,ZINC)
    for x in (-2.66,-.1,.1,2.66):
        p(x,1.86,3.087,.069,2.18,.115,FRAME)
        if not far:
            for y in (.9,2.79):
                p(x,y,3.156,.035,.035,.037,ZINC)
    for x in (-1.41,1.41):
        p(x,1.12,3.087,2.61,.079,.102,FRAME)
        p(x,.802,3.08,2.65,.087,.17,SNOW)
    p(0,3.28,3.36,6.85,.51,.145,ENAMEL)
    p(0,3.573,3.363,6.88,.093,.16,SNOW)
    p(-1.41,2.,3.105,1.74,1.44,.055,FRAME)
    p(-1.41,2.482,3.135,1.74,.47,.025,ENAMEL)
    if not far:
        for col in range(2):
            for row in range(6):
                p(-1.84+col*.84,2.117-row*.134,3.144,.687-.026*((row*7+col)%5),.018,.017,ZINC)
    for x in (-3.13,3.13):
        m.pipe((x,.18,3.21),(x,3.64,3.21),.066)
        m.pipe((x,.23,3.21),(x,.07,3.42),.068)
        p(x,1.63,3.06,.104,3.23,.11,ZINC)
    m.finish()


for profile in ("mobile", "mobile_far", "pc"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pc, far = profile=="pc", profile=="mobile_far"
    block("Panel",18.78624,0)
    block("Brick",16.59198,1)
    block("Loggia",23.33397,2)
    shelter()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(profile+".blend")))
