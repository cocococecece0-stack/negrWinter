"""Blender 5.3.1. Metric depth-only proxies for the three Poly Haven scans."""
from pathlib import Path
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

root = Path(__file__).resolve().parents[2]
out = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system = 'METRIC'
for label, budget in [('fire_hydrant', 168), ('metal_trash_can', 224), ('painted_wooden_bench', 154)]:
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(root / 'assets/scans' / (label + '.glb')))
    obj, = [o for o in bpy.context.selected_objects if o.type == 'MESH']
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    mesh = obj.data
    assert mesh.uv_layers.active and abs(min(v.co.z for v in mesh.vertices)) < .002
    dims = obj.dimensions.copy()
    # Weld UV splits only on the hidden caster. The original textured GLB
    # retains its bevels, hard edges, UVs and split normals.
    mesh.materials.clear()
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.00015)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=.00001)
    bm.to_mesh(mesh)
    bm.free()
    if label == 'fire_hydrant':
        # Fuse the intersecting nozzle and bolt shells before collapse.
        mesh.remesh_voxel_size = .012
        bpy.ops.object.voxel_remesh()
    mesh.calc_loop_triangles()
    count = len(mesh.loop_triangles)
    mod = obj.modifiers.new('Silhouette', 'DECIMATE')
    mod.ratio = min(1., budget/count)
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    # Preserve footprint and ground contact after collapse.
    for i in range(3):
        obj.scale[i] = dims[i] / obj.dimensions[i]
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mesh.transform(Matrix.Translation(Vector((0,0,-min(v.co.z for v in mesh.vertices)))))
    mesh.calc_loop_triangles()
    mesh.validate(verbose=True)
    mesh.update()
    mesh.calc_loop_triangles()
    assert not mesh.validate()
    assert all(t.area > 0 for t in mesh.loop_triangles)
    obj.name = label
    print('CASTER', label, tuple(round(d,4) for d in dims), count, len(mesh.loop_triangles))
bpy.ops.wm.save_as_mainfile(filepath=str(out))
