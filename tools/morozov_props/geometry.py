"""Hard surface tools for the Morozov prop library. Metres, +Y up, +Z front."""
import math
from math import cos, sin, pi, tau
import bpy
from mathutils import Vector, Matrix

# The integer maps to a branch of the local, single-pass prop material.
PAINT, STEEL, IRON, WOOD, SNOW, CEMENT, GLASS, RUBBER, LENS, CLOTH, PAPER, ACCENT = range(12)
DARK = (IRON, "344149")
BLACK = (RUBBER, "252e32")
ZINC = (STEEL, "a4aaa6")
RUST = (IRON, "85482d")
BONE = (PAINT, "dfd6b4")
BLUE = (PAINT, "24536a")
SIGNAL = (PAINT, "da9b32")
DISTRICT = (ACCENT, "ffffff")
OAK = (WOOD, "b07649")
BRASS = (STEEL, "c49757")
FROST = (SNOW, "e7eef2")
GLOW = (LENS, "ffe0a3")
PANE = (GLASS, "39586a")
STONE = (CEMENT, "afa99a")
UP, X, Z = Vector((0,1,0)), Vector((1,0,0)), Vector((0,0,1))


def material(key):
    kind, ink = key
    name = f"M{kind:02}_{ink}"
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    color = tuple((int(ink[j:j+2], 16)/255.)**2.2 for j in (0,2,4)) + (1.,)
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = (.53,.35,.69,.61,.84,.83,.16,.61,.31,.94,.78,.54)[kind]
    bsdf.inputs["Metallic"].default_value = .87 if kind == STEEL else .43 if kind == IRON else 0.
    if kind == LENS:
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = 1.3
    mat.diffuse_color = color
    return mat


class Part:
    """Welded per component. Each revolution/sweep is unwrapped along its length."""
    def __init__(self, name, profile):
        self.name = name
        self.far = profile == "mobile_far"
        self.pc = profile == "pc"
        self.verts, self.faces, self.keys, self.uvs, self.smooth = [], [], [], [], []
        self.frame = Matrix.Identity(4)
        self.board = 0

    def steps(self, mobile, pc, far=5):
        return far if self.far else pc if self.pc else mobile

    def vertices(self, points):
        start = len(self.verts)
        self.verts.extend(self.frame @ Vector(p) for p in points)
        return list(range(start,len(self.verts)))

    def face(self, ids, key, uv=None, smooth=False):
        self.faces.append(ids)
        self.keys.append(key)
        self.smooth.append(smooth)
        if uv is None:
            a, b, c = (self.verts[i] for i in ids[:3])
            n = (b-a).cross(c-a).normalized()
            u = (UP if abs(n.y) < .9 else -Z).cross(n).normalized()
            v = n.cross(u)
            uv = [(u.dot(self.verts[i]),v.dot(self.verts[i])) for i in ids]
        if key[0] == WOOD:
            # True atlas UVs on a photographed board. V follows the long
            # axis, including on crown bevels. Leave a four-pixel gutter.
            a,b,c = (self.verts[i] for i in ids[:3])
            n = (b-a).cross(c-a).normalized()
            v = max([X,UP,Z],key=lambda d: max(d.dot(self.verts[i]) for i in ids)
                    - min(d.dot(self.verts[i]) for i in ids))
            u = v.cross(n).normalized()
            v = n.cross(u)
            st = [(u.dot(self.verts[i]),v.dot(self.verts[i])) for i in ids]
            ss,tt = zip(*st)
            w,h = max(ss)-min(ss),max(tt)-min(tt)
            sx = (.581,.628,.694,.742)[self.board%4]
            uv = [(sx+(s-.5*(min(ss)+max(ss)))*min(.34,.032/w),
                   .584+(t-.5*(min(tt)+max(tt)))*min(.34,.298/h)) for s,t in st]
        self.uvs.extend(uv)

    def sheet(self, points, key, uv=None):
        self.face(self.vertices(points), key, uv)

    def _loft(self, rings, key, caps, smooth, wrap):
        if caps[0]:
            self.face(rings[0][::-1], key[0] if isinstance(key,list) else key)
        if caps[1]:
            self.face(rings[-1], key[-1] if isinstance(key,list) else key)
        n = len(rings[0])
        v = 0.
        for k, (lo, hi) in enumerate(zip(rings, rings[1:])):
            lengths = [(self.verts[b]-self.verts[a]).length for a,b in zip(lo,hi)]
            next_v = v + sum(lengths)/n
            u = 0.
            for j in range(n):
                i = (j+1)%n
                edge = ((self.verts[lo[j]]-self.verts[lo[i]]).length +
                        (self.verts[hi[j]]-self.verts[hi[i]]).length)*.5
                uv = [(u,v),(u+edge,v),(u+edge,next_v),(u,next_v)] if wrap else None
                self.face([lo[j],lo[i],hi[i],hi[j]],key[k] if isinstance(key,list) else key,uv,smooth)
                u += edge
            v = next_v

    def turn(self, at, sections, key, sides=None, axis=UP, caps=(True,True), phase=0.):
        """Lathe. Stations are (axial offset, radius [, second radius])."""
        sides = sides or self.steps(9,16)
        w = Vector(axis).normalized()
        u = (UP if abs(w.y) < .9 else Z).cross(w).normalized()
        v = w.cross(u)
        rings = []
        for section in sections:
            d, r = section[:2]
            r2 = section[2] if len(section)>2 else r
            p = Vector(at)+w*d
            rings.append(self.vertices(p+u*(r*cos(a))+v*(r2*sin(a))
                                       for a in (phase+tau*i/sides for i in range(sides))))
        self._loft(rings,key,caps,sides>=6,True)

    def pipe(self, path, r, key, sides=None, caps=(True,True)):
        """Parallel-transported tube section around the control polyline."""
        sides = sides or self.steps(6,10,4)
        path = list(map(Vector,path))
        rings, u = [], None
        for i,p in enumerate(path):
            w = ((p-path[max(0,i-1)]).normalized()+(path[min(len(path)-1,i+1)]-p).normalized()).normalized()
            if u is None:
                u = (UP if abs(w.y) < .9 else Z).cross(w).normalized()
            u = (u-u.dot(w)*w).normalized()
            v = w.cross(u)
            rings.append(self.vertices(p+r*(u*cos(a)+v*sin(a))
                                       for a in (tau*j/sides for j in range(sides))))
        self._loft(rings,key,caps,True,True)

    def stock(self, at, size, key, bevel=0., rot=None):
        """Milled stock. Bevel the exposed long edges and the two end cuts."""
        if key[0] == WOOD: self.board += 1
        p = Vector(at)
        a,b,c = (d*.5 for d in size)
        r = min(bevel,.30*min(size)) if not self.far else 0.
        rot = rot or Matrix.Identity(3)
        def ring(y, inset):
            ex, ez = a-inset, c-inset
            cut = max(0.,r-inset*.6)
            outline = [(ex,-ez),(-ex,-ez),(-ex,ez),(ex,ez)]
            if cut:
                outline = [(ex,-ez+cut),(ex-cut,-ez),(-ex+cut,-ez),(-ex,-ez+cut),
                           (-ex,ez-cut),(-ex+cut,ez),(ex-cut,ez),(ex,ez-cut)]
            # Outline is clockwise in XZ and therefore faces +Y.
            return self.vertices(p+rot @ Vector((x,y,z)) for x,z in outline)
        rows = [ring(-b,r),ring(-b+r,0),ring(b-r,0),ring(b,r)] if r else [ring(-b,0),ring(b,0)]
        self._loft(rows,key,(True,True),False,False)

    def beam(self, start, end, width, depth, key, bevel=0.):
        a, b = Vector(start), Vector(end)
        y = (b-a).normalized()
        x = y.cross(Z if abs(y.z)<.9 else UP).normalized()
        rot = Matrix([x,y,x.cross(y)]).transposed()
        self.stock((a+b)*.5,(width,(b-a).length,depth),key,bevel,rot)

    def finish(self):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([(x,-z,y) for x,y,z in self.verts],[],self.faces)
        palette = list(dict.fromkeys(self.keys))
        for key in palette:
            me.materials.append(material(key))
        for poly,key,smooth in zip(me.polygons,self.keys,self.smooth):
            poly.material_index = palette.index(key)
            poly.use_smooth = smooth
        uv = me.uv_layers.new(name="Metres",do_init=False)
        uv.data.foreach_set("uv",[x for pair in self.uvs for x in pair])
        assert not me.validate(verbose=True), self.name
        me.update()
        me.calc_loop_triangles()
        t = min(me.loop_triangles,key=lambda tri: tri.area)
        assert t.area > 1e-10, (self.name,t.area,[tuple(me.vertices[i].co) for i in t.vertices])
        ob = bpy.data.objects.new(self.name,me)
        bpy.context.collection.objects.link(ob)
        return ob
