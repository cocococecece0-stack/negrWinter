"""Blender 5.3.1. Project CC0 HDR photographs into a 4x4 glass backing
sheet. This decorates exterior glass only. Nothing is added behind a wall.
    cloud.sh run /path/to/glazing.py -- /outside/cache /tmp/windows.png
"""
import hashlib
import json
from pathlib import Path
import sys
from urllib.request import urlopen

import bpy
import numpy as np

cache, output = [Path(p) for p in sys.argv[sys.argv.index("--")+1:]]
cache.mkdir(parents=True, exist_ok=True)
entries = json.loads(Path(__file__).with_suffix(".json").read_text())
size = 512
atlas = np.ones((size*4,size*4,4),dtype=np.float32)
t = np.linspace(-.997,.997,size,dtype=np.float32)
x, y = np.meshgrid(t,t)
x *= 1.04
y *= .83
eye = y-.058
elevation = np.arctan2(eye,np.sqrt(1.+x*x))/np.pi
azimuth = np.arctan(x)/(2.*np.pi)


def sample(source, angle):
    # Rectilinear projection, 92 degree field of view. Wrap at the panorama
    # seam. Blender exposes the lowest scanline first, even on a .hdr file.
    h,w = source.shape[:2]
    x = (angle+azimuth)*w
    y = (.5+elevation)*h
    ui, vi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx = (x-ui).astype(np.float32)[:,:,None]
    fy = (y-vi).astype(np.float32)[:,:,None]
    bottom = (1-fx)*source[vi,ui%w]+fx*source[vi,(ui+1)%w]
    top = (1-fx)*source[vi+1,ui%w]+fx*source[vi+1,(ui+1)%w]
    rgb = (1-fy)*bottom+fy*top
    luma = (rgb @ np.array([.213,.715,.072],dtype=np.float32))[:,:,None]
    # Keep diffuse displays below the sky and roll off bare bulbs. The
    # emission multiplier and the shadow of each recess stay in Godot.
    scale = .21/max(1.e-6,float(np.median(luma)))
    rgb = (.78*rgb+.22*luma)*scale
    rgb = rgb/(1.+rgb)
    return np.maximum(rgb-.013,0.)**1.09


bpy.ops.wm.read_factory_settings(use_empty=True)
for info in entries:
    details = info["file"]
    file = cache/details["name"]
    if not file.exists():
        with urlopen(details["url"],timeout=100) as response:
            file.write_bytes(response.read())
    assert hashlib.sha256(file.read_bytes()).hexdigest()==details["sha256"]
    image = bpy.data.images.load(str(file))
    w, h = image.size
    assert (w,h)==(4096,2048)
    pixels = np.zeros((h,w,4),dtype=np.float32)
    image.pixels.foreach_get(pixels.ravel())
    for i,angle in info["directions"]:
        u,v = (i%4)*size,(3-i//4)*size
        atlas[v:v+size,u:u+size,:3] = sample(pixels[:,:,:3],angle)
    bpy.data.images.remove(image)
    print("PANES",info["id"],len(info["directions"]),flush=True)
# Apply the IEC transfer function once. The sheet is imported as sRGB.
rgb = atlas[:,:,:3]
atlas[:,:,:3] = np.where(rgb<=.0031308,rgb*12.92,1.055*rgb**(1./2.4)-.055)
packed = bpy.data.images.new("Glass",size*4,size*4,alpha=False,float_buffer=False)
packed.colorspace_settings.name = "Non-Color"
packed.pixels.foreach_set(atlas.ravel())
packed.filepath_raw = str(output)
packed.file_format = "PNG"
packed.save()
