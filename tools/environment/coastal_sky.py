"""Run using cloud.sh run coastal_sky.py -- input.hdr output.png.
Re-expose a real linear panorama for Godot ProceduralSkyMaterial.sky_cover.
"""
from array import array
import hashlib
from pathlib import Path
import statistics
import sys

import bpy

source, target = map(Path, sys.argv[sys.argv.index("--")+1:])
assert hashlib.sha256(source.read_bytes()).hexdigest() == "5244534e9cf5b606f2ff513aa00ddb161b0a4826ffd88a0d3bd03ac29247d198"
panorama = bpy.data.images.load(str(source.absolute()))
assert tuple(panorama.size) == (2048, 1024)
panorama.scale(1024, 512)
data = array('f', [0.0]) * (1024*512*4)
panorama.pixels.foreach_get(data)
# Keep diffuse colour and authored cloud shapes. Roll off the captured sun
# so the gameplay directional light remains the only high-intensity source.
green = statistics.median(data[1024*4*294+1::16])
luminance = []
for i in range(0, len(data), 4):
    y = .2126*data[i]+.7152*data[i+1]+.0722*data[i+2]
    value = (y/green)**1.42
    mapped = value/(value+.84)
    for j in range(3):
        data[i+j] = min(1., mapped*(.82+.18*data[i+j]/max(.001, y)))
    data[i+3] = 1.
    if i >= 1024*4*256:
        luminance.append(mapped)
panorama.pixels.foreach_set(data)
scene = bpy.context.scene
scene.view_settings.view_transform = "Standard"
scene.render.dither_intensity = 0
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_depth = "8"
scene.render.image_settings.color_mode = "RGB"
scene.render.image_settings.compression = 82
panorama.save_render(str(target.absolute()), scene=scene)
print("COAST_SKY", tuple(panorama.size), min(luminance), max(luminance), hashlib.sha256(target.read_bytes()).hexdigest())
