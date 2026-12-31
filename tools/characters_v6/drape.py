"""Blender 5.3.1. Fit paper patterns to the ACTUAL outer skin of the clothed
character. Coordinates are metres in the outfit bind space, not Blender Z-up.
The re-packer writes only the skinned primitive, avoiding a second skeleton.
"""
import bpy
import bmesh
from mathutils.bvhtree import BVHTree
from math import pi, sin, cos, exp
import struct
import json
import sys
import numpy as np
from pathlib import Path

ROOT = Path(sys.argv[sys.argv.index('--')+1])
BODIES = ['frost','harbor','monsoon','vesper','aviator','north12','gallery','archive','dispatch']
BAND = [0.,.085,.21,.50,.79,.915,1.]
EASE = [-.001,.0016,.003,.0042,.003,.0016,-.001]


def source(path):
    raw = path.read_bytes()
    size = struct.unpack_from('<I',raw,12)[0]
    doc = json.loads(raw[20:20+size])
    def arr(idx, width):
        a=doc['accessors'][idx]
        view=doc['bufferViews'][a['bufferView']]
        fmt={5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        return np.frombuffer(raw,fmt,a['count']*width,
                             28+size+view.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,width)
    node=next(n for n in doc['nodes'] if n['name'] in ('Jacket','Resident','North12'))
    p=doc['meshes'][node['mesh']]['primitives'][0]
    xyz=arr(p['attributes']['POSITION'],3)
    uv=arr(p['attributes']['TEXCOORD_0'],2)
    t=arr(p['indices'],1).reshape(-1,3)
    return xyz,t[uv[t[:,0],0]<2]


class Pattern:
    def __init__(self, name, tier):
        self.name=name
        self.precise=tier=='pc'
        xyz,tri=source(ROOT/(name+'-'+tier+'.glb'))
        body=bpy.data.meshes.new(name)
        body.from_pydata(xyz.tolist(),[],tri.tolist())
        body.update()
        base=bmesh.new()
        base.from_mesh(body)
        self.surface=BVHTree.FromBMesh(base)
        base.free()
        bpy.data.meshes.remove(body)
        self.rows={}

    def front(self,x,y):
        p,_,_,_=self.surface.ray_cast((x,y,-.37),(0,0,1),.36)
        if p is None: return None
        return p.z

    def sheet(self,name,points,scale=(1.,1.)):
        # Each ribbon is a single ruled surface, cut in grain direction.
        b=bmesh.new()
        uv=b.loops.layers.uv.new()
        m,n=len(points),len(points[0])
        grid=[[b.verts.new(v) for v in row] for row in points]
        for j in range(m-1):
            for i in range(n-1):
                xy=[(j,i),(j+1,i),(j+1,i+1),(j,i+1)]
                f=b.faces.new([grid[y][x] for y,x in xy])
                for loop,(y,x) in zip(f.loops,xy):
                    loop[uv].uv=(scale[0]*x/(n-1),scale[1]*y/(m-1))
        b.normal_update()
        if sum(f.normal.z for f in b.faces)>0:
            bmesh.ops.reverse_faces(b,faces=list(b.faces))
        bmesh.ops.triangulate(b,faces=list(b.faces),quad_method='BEAUTY')
        b.normal_update()
        b.verts.index_update()
        data=self.rows.setdefault(name,[[],[],[],[]])
        first=len(data[0])
        for v in b.verts:
            data[0].append(list(v.co))
            data[1].append(list(v.normal))
            data[2].append(list(next(iter(v.link_loops))[uv].uv))
        for f in b.faces:
            data[3].append([v.index+first for v in f.verts])
        b.free()

    def facing(self, material, start, stop, width, sign=0., ease=.0, height=1.):
        # Follow princess seams and the storm flap by ray projection.
        origin=np.array(start)
        direction=np.array(stop)-origin
        length=np.linalg.norm(direction)
        tangent=np.array([direction[1],-direction[0]])/length
        steps=max(6,int(length/(.012 if self.precise else .021)))
        grid=[]
        for q in np.linspace(0.,1.,steps+1):
            centre=origin+q*direction+sign*tangent*sin(pi*q)
            row=[]
            for u,lift in zip(BAND,EASE):
                x,y=centre+tangent*width*(u-.5)*(1.+ease*(q-.5))
                z=self.front(x,y)
                if z is None:break
                row.append([x,y,z-lift*height-.0018])
            if len(row)==len(BAND):grid.append(row)
        if len(grid)<4:return
        # Remove sampling spikes caused by a button or a second garment.
        g=np.array(grid)
        z=g[:,:,2].copy()
        for i in range(1,len(grid)-1):
            g[i,:,2]=np.minimum(z[i],.25*z[i-1]+.50*z[i]+.25*z[i+1])
        self.sheet(material,g)

    def fall(self,cold):
        # A doubled cowl with an asymmetric fold under the actual fitted
        # collar. Eased down the front so the chin can nod freely.
        grid=[]
        for i,(h,a,b) in enumerate([(1.434,.131,.119),(1.457,.147,.143),(1.488,.152,.149),
                                    (1.510,.146,.139),(1.504,.134,.134),(1.525,.13,.12),
                                    (1.526,.118,.109),(1.508,.090,.093),(1.458,.081,.091)]):
            row=[]
            for q in np.linspace(0.,2*pi,41 if self.precise else 29):
                front=max(0.,cos(q))
                ripple=.004*sin(5*q+i*.29)+.0018*sin(9*q-i*.4)
                row.append([(a+ripple)*sin(q),h+.010*sin(q+.68*i)-.037*front**3,
                            -.017-(b+ripple)*cos(q)])
            grid.append(row)
        self.sheet('Fold' if cold else 'Wrap',grid)

    def cut(self):
        name=self.name
        cold=name in ('frost','north12')
        rain=name in ('harbor','monsoon','gallery')
        # Raised breast yokes. On yard workwear only the reinforced diagonal
        # pen pocket and a horizontal utility seam sit above the bib.
        if name=='north12':self.fall(True)
        if name=='archive':self.fall(False)
        if name=='dispatch':
            self.facing('Utility',(-.09,1.18),(.074,1.18),.029,.003)
            self.facing('Binding6',(.042,1.083),(.043,1.185),.009)
            return
        if name=='gallery':
            for side in [-1,1]:
                self.facing('Oilskin',(.047*side,1.176),(.112*side,1.435),.082,-side*.014,.65,2.1)
                self.facing('Binding6',(.036*side,1.21),(.083*side,1.443),.008,-side*.012,.1,2.5)
            self.facing('Oilskin',(-.139,1.076),(.139,1.076),.052,.004,.01,1.6)
        if name in ('archive','vesper'):
            for side in [-1,1]:
                self.facing('Braid',(.012*side,1.072),(.14*side,1.35),.024,.036*side,.2)
            return
        if name=='aviator':
            for side in [-1,1]:
                self.facing('Utility',(.04*side,1.05),(.131*side,1.377),.021,.003*side,.0,1.5)
            return
        for side in [-1,1]:
            mat='Field' if cold else 'Oilskin'
            self.facing(mat,(.034*side,1.309),(.173*side,1.363),.035,.008*side)
            # Flap, welt and reinforced outer pocket. Stitches emerge from
            # the actual seam instead of intersecting the underlying chest.
            off=.017 if name=='harbor' else 0.
            if cold:
                self.facing(mat,(.052*side,.91),(.152*side,.929),.15,.003*side,.04,1.6)
                self.facing('Binding6',(.051*side,.979),(.153*side,.996),.035,.003*side,.1,2.3)
            else:
                self.facing(mat,(.075*side+off,.869),(.135*side+off,1.023),.037,.005*side,.08,1.35)
                self.facing('Binding6',(.075*side+off,.869),(.135*side+off,1.023),.008,.005*side,.08,2.3)
        if name=='harbor':
            self.facing('Oilskin',(.021,.72),(.025,1.398),.062,.002,.02,1.3)
        if cold:
            self.facing('Field',(-.022,.88),(-.021,1.388),.049,.002,.12,1.18)


for key in BODIES:
    for profile in ('mobile','pc'):
        job=Pattern(key,profile)
        job.cut()
        assert job.rows, key
        (ROOT/(key+'-'+profile+'.json')).write_text(json.dumps(job.rows,separators=(',',':')))
        print('DRAPE',key,profile,sum(len(row[3]) for row in job.rows.values()))
print('FINISHED',bpy.app.version_string)
