"""Small metre-scale Blender workshop. Z up, front -Y (+Z inside Godot).
One mesh and one opaque surface per item, independent of the number of finishes.
"""
from math import cos, sin, pi, tau, radians, sqrt, hypot
from itertools import accumulate

import bpy
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree

# Same order as atlas.py. Metrics are metres per repeat. For the hand-painted
# swatches UV0 instead spans a whole panel, wrap, medallion or leaf.
ROSE, CHERRY, BAMBOO, STONE, CAST, PAINT, HIDE, LINEN = range(8)
SILK, CHINA, LOTUS, SATIN, DIAL, LEAF, GLAZE, BRUSHED = range(8,16)
TINT, LIT, OPTIC = 16, 32, 64
SPAN = (1.,1.,1.,2.,2.,2.5,.4,.271,1.,1.,.22,.282,1.,1.,.3,.65)
WOOD = (ROSE,'c97d48')
DARK = (CHERRY,'8c4b30')
LACQUER = (CHERRY,'c8422c')
BRASS = (BRUSHED,'f2ce87')
BRONZE = (CAST,'c4965e')
IRON = (CAST,'55636a')
STEEL = (BRUSHED,'d0d5d1')
JADE = (PAINT,'2b8276')
INK = (PAINT,'203844')
VERMILION = (PAINT,'c44827')
IVORY = (GLAZE,'fff7df')
LOTUS_GILT = (LOTUS,'ffd382')
PORCELAIN = (CHINA,'fffcf4')
WHITE = 'ffffff'
ZERO = V((0,0,0))
X = V((1,0,0))
Y = V((0,1,0))
Z = V((0,0,1))
I = Matrix.Identity(3)


def rx(a):
    return Matrix.Rotation(a,3,'X')


def ry(a):
    return Matrix.Rotation(a,3,'Y')


def rz(a):
    return Matrix.Rotation(a,3,'Z')


def cross_frame(n):
    u = (Y if abs(n.z)>.94 else Z).cross(n).normalized()
    return u, n.cross(u).normalized()


def times(s):
    return list(accumulate(s,initial=0.))


def path_lengths(points):
    return times((b-a).length for a,b in zip(points,points[1:]))


def srgb_color(c):
    return tuple(int(c[i:i+2],16)/255 for i in range(0,6,2))


class Model:
    def __init__(self, name, profile):
        self.name = name
        self.far = profile=='mobile_far'
        self.pc = profile=='pc'
        self.v, self.f, self.data = [], [], []

    def lod(self, mobile, pc, far):
        return far if self.far else pc if self.pc else mobile

    def verts(self, points):
        first = len(self.v)
        self.v.extend(map(V,points))
        return list(range(first,len(self.v)))

    def face(self, ids, mat, uv=None, wear=0., smooth=False):
        pts = [self.v[j] for j in ids]
        n = (pts[1]-pts[0]).cross(pts[2]-pts[0]).normalized()
        if n.length < .5:
            raise ValueError((self.name, 'collapsed triangle', pts))
        if uv is None:
            # Align the grain with the longer edge of each board.
            u = max((p-pts[j-1] for j,p in enumerate(pts)),key=lambda t:t.length_squared).normalized()
            v = n.cross(u).normalized()
            span = SPAN[mat[0]%16]
            uv = [(p.dot(u)/span,p.dot(v)/span) for p in pts]
        if isinstance(wear,(float,int)):
            wear = [wear]*len(ids)
        assert len(ids)==len(uv)==len(wear)
        self.f.append(ids)
        self.data.append((mat,uv,wear,smooth))

    def quad(self, points, mat, chart=False, wear=0.):
        uv = [(0,0),(1,0),(1,1),(0,1)] if chart else None
        self.face(self.verts(points),mat,uv,wear)

    def box(self, center, size, mat, bevel=0., rot=I, wear=0., chart=False):
        """A rail with optional real corner mitres and a light-catching bevel."""
        center = V(center)
        x,y,z = (d/2 for d in size)
        b = 0 if self.far else min(bevel,x*.45,y*.45,z*.45)
        rings = []
        for h, inset in ([(-z,b),(-z+b,0),(z-b,0),(z,b)] if b else [(-z,0),(z,0)]):
            w,d = x-inset,y-inset
            c = b-inset*.57
            xy = [(-w,-d),(w,-d),(w,d),(-w,d)]
            if b:
                xy = [(-w+c,-d),(w-c,-d),(w,-d+c),(w,d-c),
                      (w-c,d),(-w+c,d),(-w,d-c),(-w,-d+c)]
            ring = self.verts(center + rot @ V((a,l,h)) for a,l in xy)
            rings.append(ring)
        for row,(low,high) in enumerate(zip(rings,rings[1:])):
            for i in range(len(low)):
                j = (i+1)%len(low)
                self.face([low[i],low[j],high[j],high[i]],mat,
                          wear=wear if (not b or row!=1 or i%2) else wear*.18)
        self.face(rings[0][::-1],mat)
        cap_uv = None
        if chart:
            cap_uv = [(.5+a/(2*w),.5+l/(2*d)) for a,l in xy]
        self.face(rings[-1],mat,cap_uv,wear*.18)

    def rod(self, a, b, width, depth, mat, bevel=0., wear=0.):
        a,b = V(a),V(b)
        z = (b-a).normalized()
        x,y = cross_frame(z)
        self.box((a+b)*.5,(width,depth,(b-a).length),mat,bevel,
                 Matrix((x,y,z)).transposed(),wear)

    def lathe(self, center, profile, mat, n=None, rot=I, cap=True, wrap=0, wear=0.,
              clock=False, phase=0., flute=0, relief=0.):
        """Profile in (height,radius). UV has a single hidden seam along +Y."""
        n = n or self.lod(16,28,8)
        base = V(center)
        theta = [phase+pi*.5+tau*i/n for i in range(n)]
        rings = []
        for h,r in profile:
            assert r>0
            rings.append(self.verts(base + rot @ V((cos(a)*r*(1.+relief*cos(flute*a)),
                                                      sin(a)*r*(1.+relief*cos(flute*a)),h)) for a in theta))
        dist = times(hypot(b-a,d-c) for (a,c),(b,d) in zip(profile,profile[1:]))
        span = SPAN[mat[0]%16]
        length = tau*max(p[1] for p in profile)
        uscale = wrap if wrap else length/span
        vscale = 1./dist[-1] if wrap else 1./span
        for k,(lo,hi) in enumerate(zip(rings,rings[1:])):
            y0,y1 = dist[k]*vscale,dist[k+1]*vscale
            for i in range(n):
                j = (i+1)%n
                u0,u1 = uscale*i/n,uscale*(i+1)/n
                self.face([lo[i],lo[j],hi[j],hi[i]],mat,[(u0,y0),(u1,y0),(u1,y1),(u0,y1)],
                          wear=wear[k] if isinstance(wear,list) else wear, smooth=True)
        if cap:
            self.face(rings[0][::-1],mat)
            uv = [(.5+.497*cos(a),.5+.497*sin(a)) for a in theta] if clock else None
            self.face(rings[-1],mat,uv)

    def cyl(self, center, radius, height, mat, n=None, rot=I, bevel=0., wear=0., clock=False):
        h = height/2
        b = 0. if self.far else min(bevel,radius*.28,h*.55)
        profile = [(-h,radius-b),(-h+b,radius),(h-b,radius),(h,radius-b)] if b else [(-h,radius),(h,radius)]
        self.lathe(center,profile,mat,n,rot,wear=wear,clock=clock)

    def pipe(self, path, radius, mat, n=None, cap=True, wear=0., smooth=True):
        """Parallel-transport rings, including a joined end for closed handles."""
        n = n or self.lod(6,9,4)
        path = list(map(V,path))
        closed = (path[0]-path[-1]).length < .00001
        lengths = path_lengths(path)
        rings = []
        radii = radius if isinstance(radius,list) else [radius]*len(path)
        span = SPAN[mat[0]%16]
        for i,p in enumerate(path):
            if closed and i==len(path)-1:
                rings.append(rings[0])
                break
            prev = path[i-1] if i else path[-2] if closed else p
            nxt = path[i+1] if i < len(path)-1 else p
            axis = ((p-prev).normalized() + (nxt-p).normalized()).normalized()
            if not i:
                u,v = cross_frame(axis)
            else:
                u = (u-axis*axis.dot(u)).normalized()
                v = axis.cross(u)
            assert u.length>.98
            rings.append(self.verts(p + radii[i]*(cos(j*tau/n)*u + sin(j*tau/n)*v) for j in range(n)))
        for k,(lo,hi) in enumerate(zip(rings,rings[1:])):
            for i in range(n):
                j = (i+1)%n
                u0,u1 = lengths[k]/span, lengths[k+1]/span
                v0,v1 = -i/n*tau*max(radii)/span, -(i+1)/n*tau*max(radii)/span
                self.face([lo[i],lo[j],hi[j],hi[i]],mat,[(u0,v0),(u0,v1),(u1,v1),(u1,v0)],
                          wear=wear,smooth=smooth)
        if cap and not closed:
            self.face(rings[0][::-1],mat)
            self.face(rings[-1],mat)

    def ring(self, center, radius, section, mat, n=None, rot=I, sides=None, wear=0.):
        n = n or self.lod(16,28,8)
        self.pipe([V(center)+rot @ V((cos(i*tau/n)*radius,sin(i*tau/n)*radius,0))
                   for i in range(n+1)],section,mat,sides,wear=wear)

    def receiver(self, across, along):
        """Subdivide the top of an axis-aligned board to catch baked shadows."""
        if self.far:
            return
        ids = self.f.pop()
        mat,_,wear,smooth = self.data.pop()
        if len(ids)==8:
            self.face([ids[i] for i in (5,6,7,0)],mat)
            self.face([ids[i] for i in (1,2,3,4)],mat)
            ids = [ids[i] for i in (0,1,4,5)]
        a,b,c,d = [self.v[i] for i in ids]
        assert abs(a.z-c.z)<1.e-6 and b.x>a.x and d.y>a.y
        span = SPAN[mat[0]%16]
        rows = [self.verts(a+(b-a)*(i/across)+(d-a)*(j/along) for i in range(across+1))
                for j in range(along+1)]
        for lo,hi in zip(rows,rows[1:]):
            for i in range(across):
                cell = [lo[i],lo[i+1],hi[i+1],hi[i]]
                uv = [(self.v[k].x/span,self.v[k].y/span) for k in cell]
                self.face(cell,mat,uv,wear[0],smooth)

    def bake(self, sharp=43., reach=.079, occluders=None):
        """Ray integration is stored in vertex alpha, independent of tiled UVs."""
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.v,[],self.f)
        mesh.update()
        assert not mesh.validate(verbose=True)
        mesh.set_sharp_from_angle(angle=radians(sharp))
        for face, data in zip(mesh.polygons,self.data):
            face.use_smooth = data[-1]
        uv = mesh.uv_layers.new(name='Surface')
        code = mesh.uv_layers.new(name='FinishWear')
        color = mesh.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='CORNER')
        if occluders and not self.far:
            # Include the feet of separately instanced props in the bake.
            # These triangles never enter the Blender or Godot meshes.
            extra = [[i+len(self.v) for i in face] for face in occluders.f]
            tree = BVHTree.FromPolygons(self.v+occluders.v,self.f+extra)
        else:
            tree = BVHTree.FromPolygons(self.v,self.f)
        hits = {}
        samples = self.lod(10,16,0)
        kernel = []
        for i in range(samples):
            h = sqrt(1-(i+.5)/samples)
            r = sqrt(1-h*h)
            kernel.append((cos(2.399963*i)*r,sin(2.399963*i)*r,h))

        def bake_corner(j,n,center):
            if self.far:
                return .95
            key = (j,tuple(round(a,2) for a in n))
            if key in hits:
                return hits[key]
            u,v = cross_frame(n)
            # Small normal bias on the visible side of a folded seam.
            origin = self.v[j].lerp(center,.028)+n*.00042
            blocked = 0.
            for a,b,h in kernel:
                hit = tree.ray_cast(origin,u*a+v*b+n*h,reach)[3]
                if hit is not None:
                    blocked += 1-hit/reach
            hits[key] = 1.-.86*blocked/samples
            return hits[key]

        normals = [n.vector.copy() for n in mesh.corner_normals]
        for polygon,(mat,chart,wear,_) in zip(mesh.polygons,self.data):
            c = srgb_color(mat[1])
            for i,idx in enumerate(polygon.loop_indices):
                j = mesh.loops[idx].vertex_index
                ao = bake_corner(j,normals[idx],polygon.center)
                uv.data[idx].uv = chart[i]
                # glTF writes the inverted second component of each Blender UV.
                code.data[idx].uv = (float(mat[0]),1.-wear[i])
                color.data[idx].color_srgb = (*c,ao)
        obj = bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj)
        material = bpy.data.materials.get('Xinhai craft')
        if not material:
            material = bpy.data.materials.new('Xinhai craft')
            material.use_nodes = True
            nodes = material.node_tree.nodes
            pigment = nodes.new('ShaderNodeVertexColor')
            pigment.layer_name = 'Pigment'
            principled = nodes.get('Principled BSDF')
            material.node_tree.links.new(pigment.outputs['Color'],principled.inputs['Base Color'])
            # Without the alpha link glTF 2.0 exports VEC3 and loses the AO.
            material.node_tree.links.new(pigment.outputs['Alpha'],principled.inputs['Alpha'])
        mesh.materials.append(material)
        mesh.calc_loop_triangles()
        print('FORM',self.name,len(mesh.loop_triangles),'triangles',len(self.v),'verts')
        return obj
