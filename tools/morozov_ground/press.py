"""Original winter tyre and outsole moulds, in metres, for headless Blender.

cloud.sh run .../press.py -- /absolute/scratch/directory
Each cell covers 512 mm x 512 mm. Bake the actual mesh height using Blender
BVH rays, with a periodic extension along Y for the wheels. Only a linear
RGBA atlas is shipped. No per-print mesh or collision in the game.
"""
from pathlib import Path
import math
import struct
import sys
import zlib
import bpy
import bmesh
from mathutils.bvhtree import BVHTree
import numpy as np

OUT = Path(sys.argv[sys.argv.index("--")+1]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
PAD = 8
N = 512-2*PAD
MM = 512/N


def prism(mesh, poly, height):
    # Shapes below are dimensioned in millimetres.
    loops = [[mesh.verts.new((x*.001, y*.001, z*.001)) for x, y in poly]
             for z in (0., height)]
    mesh.faces.new(loops[0][::-1])
    mesh.faces.new(loops[1])
    for i in range(len(poly)):
        mesh.faces.new([loops[0][i-1], loops[0][i], loops[1][i], loops[1][i-1]])


def tread(mesh, truck):
    # An unfolded 512 mm sector. Last pitch continues into the first.
    count = 6 if truck else 8
    pitch = 512/count
    for i in range(-1, count+1):
        y = (i+.13)*pitch-256
        for sign in (-1, 1):
            center = y+(pitch*.45 if sign < 0 else 0.)
            if truck:
                blocks = [
                    [(6,0),(59,15),(63,60),(29,52),(6,59)],
                    [(72,14),(135,1),(146,9),(146,59),(111,69),(76,61)]]
            else:
                blocks = [
                    [(4,0),(29,9),(33,52),(4,43)],
                    [(37,13),(66,26),(63,47),(42,36)],
                    [(39,42),(62,55),(62,73),(41,60)],
                    [(72,24),(102,31),(104,73),(68,66)]]
            for k, block in enumerate(blocks):
                prism(mesh, [(sign*x,center+dy) for x,dy in block],
                      (14 if truck else 10) - (k%2)*1.3)


def sole(mesh, lug):
    # Rounded toe cap, split heel, narrowing waist and offset traction ribs.
    outline = [(-42,-141),(31,-141),(43,-124),(47,-87),(38,-42),
               (58,44),(54,102),(38,139),(9,150),(-22,149),
               (-48,126),(-57,86),(-54,31),(-34,-35),(-48,-86)]
    prism(mesh, outline, 4)
    for s in (-1,1):
        for i, y in enumerate([-132,-104,-76, -5,23,51,79,107]):
            w = [36,42,37,38,46,51,51,40][i]
            a = 6 if y<0 else -6
            if lug:
                p = [(4,y-a),(w-15,y),(w-16,y+17),(4,y+12-a)]
                prism(mesh, [(x*s,b) for x,b in p],15)
                p = [(w-12,y+1),(w,y+3),(w-1,y+22),(w-10,y+19)]
            else:
                p = [(4,y+a),(w,y-a),(w,y+15-a),(4,y+14+a)]
            prism(mesh, [(x*s,b) for x,b in p], 13)
    prism(mesh,[(-31,130),(29,130),(19,140),(-2,146),(-25,140)],11)


def soften(field, radius):
    # Heat diffusion in the snow, not a source of random grain.
    freq = np.fft.fftfreq(N)
    kernel = np.exp(-2*math.pi**2*(radius/MM)**2*(freq[:,None]**2+freq**2))
    return np.fft.ifft2(np.fft.fft2(field)*kernel).real


def bake(index, name):
    bm = bmesh.new()
    if index<2:
        tread(bm, index==1)
    else:
        sole(bm, index==3)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.bevel(bm, geom=list(bm.edges),offset=.00085,segments=2,affect='EDGES')
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    tree = BVHTree.FromBMesh(bm)
    data = bpy.data.meshes.new(name)
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    obj.location.x = index*.38
    points = ((np.arange(N)+.5)*MM-256)*.001
    depth = np.zeros((N,N))
    for j, y in enumerate(points):
        for i, x in enumerate(points):
            if abs(x) > (.16 if index<2 else .07):
                continue
            hit = tree.ray_cast((x,y,.04),(0,0,-1),.06)[0]
            if hit is not None:
                depth[j,i] = hit.z*1000
    assert depth.max()>9 and depth.max()<16
    compression = soften(depth,1.75)
    rim = np.maximum(0,soften(depth,7)-soften(depth,3))
    relief = .40*rim-compression
    sx, sy = [(np.roll(relief,1,k)-np.roll(relief,-1,k))/(2*MM) for k in (1,0)]
    norm = np.sqrt(sx*sx+sy*sy+1.)
    # RG slopes, B compressed depth, A displaced snow lip. Stored in the
    # increasing UV direction, not screen space. No sRGB conversion.
    packed = np.stack([.5+.5*sx/norm,.5+.5*sy/norm,compression/15,rim/3],axis=2)
    return np.pad(packed,((PAD,PAD),(PAD,PAD),(0,0)),mode='wrap')


def chunk(tag,payload):
    return (struct.pack('>I',len(payload))+tag+payload+
            struct.pack('>I',zlib.crc32(tag+payload)))


def save_data_png(path, values):
    # Alpha is a scalar independent of RGB, never premultiply these bytes.
    pixels = np.round(values.clip(0,1)*255).astype(np.uint8)
    rows = b''.join(b'\0'+r.tobytes() for r in pixels)
    header = struct.pack('>2I5B',1024,1024,8,6,0,0,0)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',header)+
                     chunk(b'IDAT',zlib.compress(rows,9))+chunk(b'IEND',b''))


atlas = np.zeros((1024,1024,4))
for i, label in enumerate(['Snow tyre','Freight tyre','Street boot','Work boot']):
    x,y = i%2*512,i//2*512
    atlas[y:y+512,x:x+512,:] = bake(i,label)
save_data_png(OUT/'winter_press.png',atlas)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'moulds.blend'),compress=True)
print('WINTER_PRESS_OK',bpy.app.version_string,len(bpy.context.scene.objects))
