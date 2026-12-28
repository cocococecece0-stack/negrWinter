"""Run in Blender 5.3.1 with -- OUTPUT_DIR CACHE_DIR. Source data is Poly Haven CC0."""
import hashlib
import sys
from pathlib import Path
from math import radians
import bpy
from mathutils import Vector

assets = Path(__file__).resolve().parents[2] / "assets"
out, cache = [Path(p).resolve() for p in sys.argv[sys.argv.index("--")+1:]]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system = "METRIC"
# Cache files from https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/NAME/NAME_arm_1k.jpg
external = {"painted_wooden_bench": "754ecc7f47b1e5d032e45e22334954f1",
            "fire_hydrant": "22a64a6b558956476a5e1140a510704f"}

def scan(path, width):
    image = bpy.data.images.load(str(path))
    image.colorspace_settings.name = "Non-Color"
    image.scale(width, width)
    return image

def save(image, stem):
    image.file_format = "PNG"
    image.filepath_raw = str(out / (stem + ".png"))
    image.save()
    bpy.data.images.remove(image)

for prop in [*external, "metal_trash_can"]:
    if prop in external:
        arm = cache / (prop + ".jpg")
        assert hashlib.md5(arm.read_bytes()).hexdigest() == external[prop]
    else:
        arm = assets / "pbr_library/basket_arm_1k.jpg"
    save(scan(arm, 512), prop + "_arm")
    if prop != "painted_wooden_bench":
        for suffix in ("diff", "nor_gl"):
            save(scan(assets / f"{prop}_{suffix}_1k.jpg", 512), prop + "_" + suffix)
save(scan(assets / "morozov_v3/road.png", 1024), "asphalt_macro")

# Retain the original UV islands. Two 512px sheets, one opaque surface.
name = "outdoor_table_chair_set_01"
kit = assets / "streetscape" / name
for suffix in ("diff", "nor_gl", "arm"):
    atlas = bpy.data.images.new(suffix, width=512, height=1024, alpha=False)
    atlas.colorspace_settings.name = "Non-Color"
    for i, part in enumerate(("table", "chair")):
        sheet = scan(kit / "textures" / f"{name}_{part}_{suffix}_1k.jpg", 512)
        pixels = 4*512*512
        atlas.pixels[i*pixels:(i+1)*pixels] = sheet.pixels[:]
        bpy.data.images.remove(sheet)
    save(atlas, "bistro_" + suffix)

bpy.ops.import_scene.gltf(filepath=str(kit / (name + ".gltf")))
models = list(bpy.context.selected_objects)
for obj in models:
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    mesh = obj.data
    chair = "chair" in obj.name
    low = min(v.co.z for v in mesh.vertices)
    center = sum((Vector(v) for v in obj.bound_box), Vector()) / 8
    seat = (.875 if center.y > 0 else -.875) if chair else 0.
    obj.location = Vector((-center.x,seat-center.y,-low))
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    for corner in mesh.uv_layers.active.data:
        assert -.001 <= corner.uv.y <= 1.001
        corner.uv.y = (corner.uv.y+int(chair))*.5
    mesh.materials.clear()
    # Keep source bevel loops and normal seams. Collapse only small details.
    mod = obj.modifiers.new("Mobile", "DECIMATE")
    mod.ratio = .35 if chair else .42
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mesh.set_sharp_from_angle(angle=radians(38))
    norm = obj.modifiers.new("Split normals", "WEIGHTED_NORMAL")
    norm.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=norm.name)

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.join()
obj = bpy.context.object
obj.name = "Bistro"
mesh = obj.data
mesh.validate()
mesh.update()
mesh.calc_loop_triangles()
assert not mesh.validate() and mesh.uv_layers.active
print("BISTRO", obj.dimensions, len(mesh.loop_triangles))
assert obj.dimensions.x < .81 and obj.dimensions.y < 2.8
bpy.ops.wm.save_as_mainfile(filepath=str(cache / "bistro.blend"))
