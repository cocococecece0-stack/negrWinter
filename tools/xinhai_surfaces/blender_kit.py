"""Xinhai drain and footway datum. Run in pinned Blender 5.3.1 via cloud.sh run."""

from __future__ import annotations

import argparse
import json
from math import cos, pi, sin
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Vector
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets"
# Photographic coordinates are metres divided by the Poly Haven tile extent.
# IDs are also the material-slot order, independent of object creation order.
FINISHES = {
    "asphalt": ("asphalt_02", 3.0, (0.80, 0.88, 0.91), "rough"),
    "stone": ("streets/stone_pavers", 2.0, (1.32, 1.65, 2.02), "arm"),
    "concrete": ("streets/concrete_slab_wall_02", 2.1023, (1.0, 1.0, 0.98), "arm"),
    "timber": ("streets/dark_wood", 2.0, (1.45, 1.8, 2.2), "arm"),
    "iron": ("shipyard/metal_plate_02", 2.0, (1.14, 1.28, 1.46), "arm"),
    "trough": ("shipyard/metal_plate_02", 2.0, (0.08, 0.10, 0.13), "arm"),
    "key": ("shipyard/metal_plate_02", 2.0, (2.15, 1.76, 1.15), "arm"),
    "soil": ("environment/forest_ground", 3.15, (0.77, 0.83, 0.81), "rough"),
}
SLOTS = list(FINISHES)


class Builder:
    """Closed cross-sections. +Z up in Blender and +X along the street."""

    def __init__(self):
        self.xyz, self.polys, self.slots = [], [], []
        self.offset = Vector((0.0, 0.0, 0.0))

    def surface(self, indices, finish):
        self.polys.append(tuple(indices))
        self.slots.append(SLOTS.index(finish))

    def prism(self, profile, a, b, finish, axis="z"):
        # CCW cross-sections in XY for +Z and YZ for +X.
        k = len(self.xyz)
        n = len(profile)
        for depth in (a, b):
            for u, v in profile:
                p = (u, v, depth) if axis == "z" else (depth, u, v)
                self.xyz.append(self.offset + Vector(p))
        self.surface(reversed(range(k, k + n)), finish)
        self.surface(range(k + n, k + 2 * n), finish)
        for i in range(n):
            p, q = k + i, k + (i + 1) % n
            self.surface((p, q, q + n, p + n), finish)

    def block(self, x, y, lo, hi, w, d, finish, drift=0.0):
        self.prism(
            [
                (x - w / 2 - drift, y - d / 2),
                (x + w / 2 - drift, y - d / 2),
                (x + w / 2 + drift, y + d / 2),
                (x - w / 2 + drift, y + d / 2),
            ],
            lo,
            hi,
            finish,
        )

    def nut(self, x, y, lo, hi, r, sides=6):
        self.prism(
            [(x + r * cos(2 * pi * i / sides), y + r * sin(2 * pi * i / sides)) for i in range(sides)],
            lo,
            hi,
            "key",
        )

    def curb(self):
        # 6 mm setting gap, 22 mm upstand, a low arris on the footway.
        self.prism(
            [
                (-0.1, -0.009),
                (0.1, -0.009),
                (0.1, 0.004),
                (0.086, 0.020),
                (0.073, 0.022),
                (-0.073, 0.022),
                (-0.089, 0.019),
                (-0.1, 0.006),
            ],
            -0.622,
            0.622,
            "concrete",
            axis="x",
        )

    def drain(self, level=1):
        # A dark 2 mm bed is below the open slots, just above the road datum.
        self.block(0.0, 0.0, -0.009, 0.002, 0.994, 0.219, "trough")
        for side in (-1, 1):
            self.block(0.0, side * 0.099, 0.002, 0.016, 0.994, 0.021, "iron")
            self.block(side * 0.476, 0.0, 0.002, 0.016, 0.042, 0.177, "iron")
        if level == 0:
            for i in range(-5, 6):
                self.block(i * 0.0825, 0.0, 0.002, 0.014, 0.046, 0.177, "iron")
            return
        self.block(0.0, 0.0, 0.002, 0.015, 0.91, 0.016, "iron")
        for i in range(-9, 10):
            for side in (-1, 1):
                self.block(
                    i * 0.0475, side * 0.04825, 0.002, 0.014, 0.022, 0.0805, "iron", 0.012 * side
                )
        for side in (-1, 1):
            for y in (-0.062, 0.062):
                self.nut(side * 0.476, y, 0.016, 0.019, 0.012)
                if level > 1:
                    self.nut(side * 0.476, y, 0.019, 0.0205, 0.0075)

    def sample(self, level):
        # Distinct pieces in a single atlas. No floating comparison cards.
        self.offset = Vector((0.0, -0.85, 0.0))
        self.block(0.0, 0.0, -0.08, 0.0, 1.998, 0.99, "asphalt")
        self.offset.y = -0.247
        self.curb()
        for x in (-0.81, 0.81):
            self.block(x, 0.0, -0.009, 0.019, 0.36, 0.20, "concrete")
        self.offset.y = -0.035
        for x in (-0.5, 0.5):
            self.offset.x = x
            self.drain(level)
        self.offset = Vector((0.0, 0.0, 0.0))
        self.block(0.0, 0.575, -0.08, 0.016, 1.995, 0.996, "stone")
        self.block(-0.82, 1.3, -0.08, 0.01, 0.36, 0.44, "soil")
        self.block(0.82, 1.3, -0.08, 0.01, 0.36, 0.44, "soil")
        for i in range(3):
            self.block(0.0, 1.15 + i * 0.147, -0.04, 0.033, 1.264, 0.137, "timber")
            if level > 0:
                for x in (-0.553, 0.553):
                    self.nut(x, 1.15 + i * 0.147, 0.033, 0.035, 0.0105)
        # One polished rail head in an open flangeway.
        self.block(0.0, 1.628, -0.08, 0.004, 1.995, 0.20, "trough")
        if level == 0:
            self.block(0.0, 1.628, 0.004, 0.079, 1.994, 0.053, "iron")
            return
        self.prism(
            [
                (1.576, 0.004),
                (1.68, 0.004),
                (1.68, 0.018),
                (1.649, 0.028),
                (1.649, 0.054),
                (1.66, 0.062),
                (1.66, 0.075),
                (1.65, 0.079),
                (1.606, 0.079),
                (1.596, 0.075),
                (1.596, 0.062),
                (1.607, 0.054),
                (1.607, 0.028),
                (1.576, 0.018),
            ],
            -0.997,
            0.997,
            "iron",
            axis="x",
        )

    def object(self, name, bevel=0.0, segments=1):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.xyz, [], self.polys)
        for f, slot in zip(mesh.polygons, self.slots, strict=True):
            f.material_index = slot
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        if bevel:
            bmesh.ops.bevel(
                bm,
                geom=list(bm.edges),
                offset=bevel,
                segments=segments,
                clamp_overlap=True,
                affect="EDGES",
                material=-1,
            )
        bmesh.ops.triangulate(
            bm, faces=[f for f in bm.faces if len(f.verts) > 4], ngon_method="EAR_CLIP"
        )
        assert all(e.is_manifold for e in bm.edges), name
        assert all(f.calc_area() > 1.0e-12 for f in bm.faces), name
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        return obj


def make_source_uv(mesh):
    # Explicit right-handed tangents on each projected face. Texture V
    # points to Blender +Y (Godot -Z) on the horizontal plane.
    layer = mesh.uv_layers.new(name="Photo")
    for f in mesh.polygons:
        n = f.normal
        k = max(range(3), key=lambda i: abs(n[i]))
        u = Vector((0.0, 1.0, 0.0)) if k == 0 else Vector((1.0, 0.0, 0.0))
        v = n.cross(u).normalized()
        u = v.cross(n)
        tile = FINISHES[SLOTS[f.material_index]][1]
        for li in f.loop_indices:
            p = mesh.vertices[mesh.loops[li].vertex_index].co
            layer.data[li].uv = (p.dot(u) / tile + 0.54, p.dot(v) / tile + 0.63)
    return layer


def pack_bake_uv(mesh, size):
    """Pack unmirrored face charts at a common density, with a 2 px minimum."""
    islands = []
    for face in mesh.polygons:
        pts = [mesh.vertices[i].co for i in face.vertices]
        # Keep horizontal islands aligned to their longest edge.
        u = max((b - a for a, b in zip(pts, pts[1:] + pts[:1])), key=lambda d: d.length).normalized()
        v = face.normal.cross(u).normalized()
        xy = np.asarray([(p.dot(u), p.dot(v)) for p in pts])
        xy -= xy.min(axis=0)
        w, h = xy.max(axis=0)
        assert min(w, h) > 0.0
        islands.append((int(face.index), w, h, xy))
    islands.sort(key=lambda i: -i[2])
    pad = max(1, round(size / 512))

    def shelves(density):
        x = y = shelf = 0
        placed = {}
        for i, w, h, xy in islands:
            # At least 2x2 pixels on the smallest facets, plus a gutter
            # on each side for mip-safe extension during baking.
            tw, th = max(2, int(np.ceil(w * density))), max(2, int(np.ceil(h * density)))
            if tw + 2 * pad > size:
                return {}
            if x + tw + 2 * pad > size:
                x, y, shelf = 0, y + shelf, 0
            if y + th + 2 * pad > size:
                return {}
            placed[i] = (x + pad, y + pad, tw, th)
            shelf = max(shelf, th + 2 * pad)
            x += tw + 2 * pad
        return placed

    lo, hi = 0.0, float(size * 2)
    for _ in range(24):
        trial = 0.5 * (lo + hi)
        if shelves(trial):
            lo = trial
        else:
            hi = trial
    layout = shelves(lo)
    assert len(layout) == len(islands) and lo > 1.0
    uv = mesh.uv_layers.new(name="Bake")
    occupied = np.zeros((size, size), dtype=np.uint8)
    area = 0.0
    for i, w, h, xy in islands:
        x, y, tw, th = layout[i]
        box = occupied[y - pad : y + th + pad, x - pad : x + tw + pad]
        assert not box.any()
        box.fill(1)
        coords = (xy / (w, h) * (tw, th) + (x, y)) / size
        for li, co in zip(mesh.polygons[i].loop_indices, coords, strict=True):
            uv.data[li].uv = co
        area += mesh.polygons[i].area * tw * th / (w * h)
    mesh.uv_layers.active = uv
    uv.active_render = True
    return dict(
        islands=len(islands),
        gutter_px=2 * pad,
        texels_m=round(lo, 1),
        coverage=round(float(area / size**2), 4),
        overlap_pairs=0,
    )


def init_scene(samples):
    assert bpy.app.version[:3] == (5, 3, 1), bpy.app.version_string
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.render.engine = "CYCLES"
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.seed = 93415
    scene.render.bake.use_clear = True
    scene.render.bake.margin_type = "EXTEND"
    scene.render.bake.normal_space = "TANGENT"
    scene.render.bake.normal_g = "POS_Y"
    scene.render.bake.use_selected_to_active = False
    return scene


def image_node(tree, image, vector=None):
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    node.label = image.name
    if vector is not None:
        tree.links.new(vector, node.inputs["Vector"])
    return node


def photo_graph(finish):
    stem, tile, tint, mode = FINISHES[finish]
    if finish == "soil":
        files = [ASSETS / (stem + key + ".jpg") for key in ("", "_normal", "_rough")]
    else:
        files = [ASSETS / (stem + "_" + key + "_1k.jpg") for key in ("diff", "nor_gl", mode)]
    material = bpy.data.materials.new("Source_" + finish)
    tree = material.node_tree
    tree.nodes.clear()
    uv = tree.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "Photo"
    nodes = []
    for i, file in enumerate(files):
        image = bpy.data.images.load(str(file), check_existing=True)
        image.colorspace_settings.name = "Non-Color" if i else "sRGB"
        nodes.append(image_node(tree, image, uv.outputs[0]))
    color, normal, data = nodes
    mult = tree.nodes.new("ShaderNodeMixRGB")
    mult.blend_type = "MULTIPLY"
    mult.inputs[0].default_value = 1.0
    mult.inputs[2].default_value = (*tint, 1.0)
    tree.links.new(color.outputs[0], mult.inputs[1])
    normal_map = tree.nodes.new("ShaderNodeNormalMap")
    normal_map.uv_map = "Photo"
    tree.links.new(normal.outputs[0], normal_map.inputs["Color"])
    surface = tree.nodes.new("ShaderNodeBsdfPrincipled")
    tree.links.new(normal_map.outputs[0], surface.inputs["Normal"])
    tree.links.new(mult.outputs[0], surface.inputs["Base Color"])
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    emit = tree.nodes.new("ShaderNodeEmission")
    mask = data.outputs[0]
    if mode == "rough":
        pack = tree.nodes.new("ShaderNodeCombineColor")
        pack.inputs[0].default_value = 1.0
        tree.links.new(mask, pack.inputs[1])
        pack.inputs[2].default_value = 0.0
        mask = pack.outputs[0]
    tree.links.new(surface.outputs[0], output.inputs["Surface"])
    return material, (mult.outputs[0], mask, surface, emit, output)


def pixels(image):
    buf = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(buf)
    assert np.all(np.isfinite(buf))
    return buf.reshape((-1, 4))


def atlas_material(images):
    mat = bpy.data.materials.new("Xinhai wet-street reference")
    tree = mat.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    out.location = (530, 160)
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (190, 170)
    tree.links.new(bsdf.outputs[0], out.inputs["Surface"])
    color, normal, orm = [image_node(tree, images[key]) for key in ("BaseColor", "NormalGL", "ORM")]
    for n, y in zip([color, orm, normal], [520, 135, -250]):
        n.location = (-630, y)
    tree.links.new(color.outputs[0], bsdf.inputs["Base Color"])
    bump = tree.nodes.new("ShaderNodeNormalMap")
    bump.location = (-197, -255)
    tree.links.new(normal.outputs[0], bump.inputs["Color"])
    tree.links.new(bump.outputs[0], bsdf.inputs["Normal"])
    split = tree.nodes.new("ShaderNodeSeparateColor")
    split.location = (-378, 110)
    tree.links.new(orm.outputs[0], split.inputs[0])
    tree.links.new(split.outputs[1], bsdf.inputs["Roughness"])
    tree.links.new(split.outputs[2], bsdf.inputs["Metallic"])
    group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    group.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    occlusion = tree.nodes.new("ShaderNodeGroup")
    occlusion.node_tree = group
    occlusion.location = (-120, 260)
    tree.links.new(split.outputs[0], occlusion.inputs[0])
    return mat


def bake_kit(scene, obj, out, stats):
    dest = out / "maps"
    dest.mkdir(exist_ok=True)
    mesh = obj.data
    size = stats["size"]
    graphs = []
    for key in SLOTS:
        mat, graph = photo_graph(key)
        mesh.materials.append(mat)
        graphs.append(graph)
    counts = {k: sum(f.material_index == i for f in mesh.polygons) for i, k in enumerate(SLOTS)}
    print("XH_PHOTO_FACES", counts, flush=True)
    omitted = {"key"} if stats["profile"] == "mobile_far" else set()
    assert {k for k, n in counts.items() if n == 0} == omitted
    stats["faces_per_finish"] = counts
    stats["range"] = {}
    scene.render.bake.margin = stats["gutter_px"] // 2
    scene.render.bake.target = "IMAGE_TEXTURES"
    maps = {}
    for key, kind in [
        ("BaseColor", "EMIT"),
        ("NormalGL", "NORMAL"),
        ("Contact", "AO"),
        ("ORM", "EMIT"),
    ]:
        image = bpy.data.images.new(key, width=size, height=size, alpha=False, float_buffer=False)
        image.colorspace_settings.name = "sRGB" if key == "BaseColor" else "Non-Color"
        for color, mask, surface, emit, output in graphs:
            tree = surface.id_data
            if kind == "EMIT":
                tree.links.new(color if key == "BaseColor" else mask, emit.inputs["Color"])
                tree.links.new(emit.outputs[0], output.inputs["Surface"])
            else:
                tree.links.new(surface.outputs[0], output.inputs["Surface"])
            tex = image_node(tree, image)
            for node in tree.nodes:
                node.select = node == tex
            tree.nodes.active = tex
        scene.cycles.samples = stats["samples"] if kind == "AO" else 1
        print("XH_BAKE", kind, key, scene.cycles.samples, flush=True)
        result = bpy.ops.object.bake(type=kind, uv_layer="Bake", margin=scene.render.bake.margin)
        assert "FINISHED" in result
        value = pixels(image)
        if key == "Contact":
            contact = value[:, 0].copy()
        if key == "ORM":
            value[:, 0] *= contact
            image.pixels.foreach_set(value.ravel())
            image.update()
        ranges = [
            (round(float(channel.min()), 4), round(float(channel.max()), 4))
            for channel in value[:, :3].T
        ]
        stats["range"][key] = ranges
        assert max(b - a for a, b in ranges) > 0.12, (key, ranges)
        image.file_format = "PNG"
        image.filepath_raw = str(dest / (key + ".png"))
        image.save()
        maps[key] = bpy.data.images.load(image.filepath_raw, check_existing=False)
        maps[key].colorspace_settings.name = image.colorspace_settings.name
        maps[key].pack()
    mesh.materials.clear()
    for f in mesh.polygons:
        f.material_index = 0
    mesh.uv_layers.remove(mesh.uv_layers["Photo"])
    mesh.materials.append(atlas_material(maps))
    scene.cycles.samples = stats["samples"]
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "QuayDatum.blend"), compress=True)
    print("XH_CYCLES_PASS", stats["range"], flush=True)


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("out", type=Path)
    cli.add_argument("--profile", choices=["pc", "mobile", "mobile_far"], default="pc")
    cli.add_argument("--size", type=int)
    cli.add_argument("--samples", type=int, default=32)
    cli.add_argument("--geometry-only", action="store_true")
    opt = cli.parse_args(sys.argv[sys.argv.index("--") + 1 :])
    out = opt.out.resolve()
    out.mkdir(exist_ok=True, parents=True)
    scene = init_scene(opt.samples)
    sample = Builder()
    levels = {"pc": 2, "mobile": 1, "mobile_far": 0}
    level = levels[opt.profile]
    if not opt.size:
        opt.size = [512, 1024, 2048][level]
    sample.sample(level)
    obj = sample.object("QuayDatum", 0.0011 if level == 2 else 0.0, 1)
    mesh = obj.data
    make_source_uv(mesh)
    stats = pack_bake_uv(mesh, opt.size)
    mesh.calc_loop_triangles()
    stats.update(
        profile=opt.profile,
        triangles=len(mesh.loop_triangles),
        vertices=len(mesh.vertices),
        blender=bpy.app.version_string,
        samples=opt.samples,
        size=opt.size,
    )
    print("XH_UV", stats, flush=True)
    if not opt.geometry_only:
        bake_kit(scene, obj, out, stats)
    (out / "authoring.json").write_text(json.dumps(stats, indent=2) + "\n")


if __name__ == "__main__":
    main()
