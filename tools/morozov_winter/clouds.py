"""Blender -b --python clouds.py -- overcast_soil_puresky_2k.hdr overcast.png"""
import hashlib
import pathlib
import struct
import sys
import zlib
import bpy
import numpy as np

source, target = map(pathlib.Path, sys.argv[sys.argv.index('--')+1:])
assert hashlib.md5(source.read_bytes()).hexdigest() == '877caf0680d7269037995f6567a67103'
sky = bpy.data.images.load(str(source.absolute()))
w, h = sky.size
assert (w, h) == (2048, 1024)
rgba = np.empty(w * h * 4, dtype='f')
sky.pixels.foreach_get(rgba)
luma = rgba.reshape(h, w, 4)[::-1, :, :3] @ np.array([.2126, .7152, .0722])
# The sky carries only large, soft structures. Downsample in linear
# light to a 1K mobile resource before the exposure transform.
w, h = w//2, h//2
luma = luma.reshape(h,2,w,2).mean(axis=(1,3))
# Linear exposure centred on the actual cloud deck. Compress highlights
# before encoding sRGB. Tint per weather preset in the engine.
mid = np.median(luma[32:215])
v = np.power(np.clip(luma / mid, 0, 5), 1.65)
v = v / (v + .65)
encoded = np.rint(np.maximum(0, 1.055 * v ** (1/2.4) - .055) * 255).astype('u1')
def chunk(name, data):
    return struct.pack('>I',len(data)) + name + data + struct.pack('>I', zlib.crc32(name+data))
target.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,0,0,0,0))
                   + chunk(b'IDAT',zlib.compress(b''.join(b'\0'+line.tobytes() for line in encoded),9))
                   + chunk(b'IEND',b''))
