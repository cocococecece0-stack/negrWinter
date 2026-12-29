"""blender -b -t 3 --factory-startup --python-exit-code 1 -P tools/architecture_identity/build.py -- morozov
Metres, Y vertical, street towards +Z. One indexed surface, material and cavity in UV2.
"""
import bpy
import bmesh
import math
import runpy
import sys
from math import sin, cos, pi
from pathlib import Path

here = Path(__file__).resolve().parent
out = here.parents[1] / 'assets/architecture_identity'
out.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
CEMENT, BRICK, IRON, STONE, BRASS, RED, LIME, SLATE = range(8)
materials = [bpy.data.materials.new(f'slot{i}') for i in range(8)]
spans = [2.10, 3., 2., 2., 2., 2., 2.10, 2.]

class Order:
    def __init__(self, name, far):
        self.name = name + ('Far' if far else '')
        self.far = far
        self.v, self.f, self.labels, self.edges = [], [], [], []

    def solid(self, lower, upper, mat, bevel=0., ao=1.):
        start = len(self.v)
        self.v.extend((x, -z, y) for x,y,z in lower + upper)
        n = len(lower)
        self.f.extend([list(range(start, start+n)), list(range(start+n, start+n*2))])
        for i in range(n):
            a, b = start+i, start+(i+1)%n
            self.f.append([a, b, b+n, a+n])
        self.labels.extend([(mat,ao)]*(n+2))
        if bevel and not self.far:
            self.edges.append((start, start+2*n, bevel))

    def prism(self, profile, back, face, mat, bevel=0., ao=1.):
        self.solid(*[[(x,y,z) for x,y in profile] for z in (back, face)],mat,bevel,ao)

    def beam(self, x,y,z, w,h,d, mat, bevel=0., ao=1.):
        a,b = w*.5,h*.5
        self.prism([(x-a,y-b),(x+a,y-b),(x+a,y+b),(x-a,y+b)],z-d*.5,z+d*.5,mat,bevel,ao)

    def taper(self,x,y,z,w,d,top_w,top_d,h,mat,bevel=0.,ao=1.,shift=0.):
        def ring(y,z,a,b):
            return [(x+i*a/2,y,z+j*b/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
        self.solid(ring(y,z,w,d),ring(y+h,z+shift,top_w,top_d),mat,bevel,ao)

    def drum(self,x,y,z,r,t,h,mat,sides=8):
        def ring(y,r):
            return [(x+r*cos(i*2*pi/sides),y,z+r*sin(i*2*pi/sides)) for i in range(sides)]
        self.solid(ring(y,r),ring(y+h,t),mat)

    def arch(self, x,y,z,r,rise,width,depth,mat,steps=10,angle=pi):
        # A single continuous extruded archivolt, open underneath.
        p = []
        for d, order in [(width,range(steps+1)),(0.,reversed(range(steps+1)))]:
            for i in order:
                a = math.copysign(pi*.5,angle) + (i/steps-.5)*angle
                p.append((x+(r+d)*cos(a), y+(rise+d)*sin(a)))
        self.prism(p,z-depth*.5,z+depth*.5,mat)

    def export(self):
        m = bpy.data.meshes.new(self.name)
        m.from_pydata(self.v,[],self.f)
        obj = bpy.data.objects.new(self.name,m)
        bpy.context.collection.objects.link(obj)
        for mat in materials:
            m.materials.append(mat)
        bm = bmesh.new()
        bm.from_mesh(m)
        occlusion = bm.faces.layers.float.new('cavity')
        for f,(slot,ao) in zip(bm.faces,self.labels):
            f.material_index = slot
            f[occlusion] = ao
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        # A bevel reindexes vertices. Keep the original edge handles for each solid.
        original = list(bm.verts)
        for lo,hi,width in self.edges:
            edges = list(dict.fromkeys(e for v in original[lo:hi] for e in v.link_edges))
            bmesh.ops.bevel(bm,geom=edges,offset=width,segments=1,affect='EDGES',clamp_overlap=True)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        bm.normal_update()
        uv = bm.loops.layers.uv.new('Metres')
        uv2 = bm.loops.layers.uv.new('Finish')
        for e in bm.edges:
            e.smooth = e.is_manifold and e.calc_face_angle(0.)<math.radians(38)
        for f in bm.faces:
            f.smooth = True
            slot = f.material_index
            normal = f.normal
            axis = max(range(3),key=lambda i:abs(normal[i]))
            for l in f.loops:
                u,v = [n for i,n in enumerate(l.vert.co) if i!=axis]
                if (normal[axis]<0) != (axis==1):
                    u = -u
                l[uv].uv = (u/spans[slot],v/spans[slot])
                l[uv2].uv = ((slot+.5)/8,1.-(f[occlusion] or 1.))
        assert all(f.calc_area()>1e-9 for f in bm.faces),self.name
        bm.to_mesh(m)
        bm.free()
        bpy.context.view_layer.objects.active = obj
        mod = obj.modifiers.new('Weighted mitres','WEIGHTED_NORMAL')
        mod.keep_sharp = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        print(self.name,len(m.polygons),'triangles')

def model(fn):
    for far in (False,True):
        p = Order(fn.__name__,far)
        fn(p)
        p.export()
    return fn

city = sys.argv[sys.argv.index('--')+1]
runpy.run_path(str(here/(city+'.py')),init_globals=globals())
bpy.ops.export_scene.gltf(filepath=str(out/(city+'.glb')),export_format='GLB',
    export_materials='NONE',export_yup=True,export_animations=False,
    export_texcoords=True,export_tangents=True,export_extras=False)
