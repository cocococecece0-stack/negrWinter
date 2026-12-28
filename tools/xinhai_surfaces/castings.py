"""Bake local contact on the two instanced street details. Output plain Wavefront."""
import argparse
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from blender_kit import Builder, SLOTS, init_scene, make_source_uv  # noqa: E402


def fnum(value):
    v = round(float(value),6)
    return f"{v:.6f}".rstrip("0").rstrip(".") if v else "0"


def bake_part(folder, name, fast):
    scene = init_scene(48)
    model = Builder()
    if name == "kerb":
        model.curb()
    else:
        model.drain(0 if fast else 1)
    obj = model.object(name)
    mesh = obj.data
    make_source_uv(mesh)
    for slot in SLOTS:
        mesh.materials.append(bpy.data.materials.new(slot))
    attribute = mesh.color_attributes.new(name="Contact",type="FLOAT_COLOR",domain="CORNER")
    mesh.color_attributes.active_color = attribute
    scene.render.bake.target = "VERTEX_COLORS"
    assert "FINISHED" in bpy.ops.object.bake(type="AO",target="VERTEX_COLORS")
    assert len(attribute.data) == len(mesh.loops)
    mesh.calc_loop_triangles()
    # Index position+colour, UV and flat normals independently. Convert
    # Blender XYZ to Godot X,Z,-Y with no reflection or handedness change.
    streams = [{}, {}, {}]
    faces = []
    shade = []
    for face in mesh.polygons:
        kind = SLOTS[face.material_index]
        nz = face.normal.z
        # The solid bed and bars were baked with their underside in place.
        # Delete those triangles only after the contact bake.
        if nz < -.96 or (fast and nz < .8) or (kind == "trough" and nz < .8):
            continue
        indices = []
        for i in face.loop_indices:
            co = mesh.vertices[mesh.loops[i].vertex_index].co
            normal = face.normal
            u,v = mesh.uv_layers["Photo"].data[i].uv
            ao = max(0.,min(1.,round(attribute.data[i].color[0]*63.)/63.))
            shade.append(ao)
            # R carries AO, G distinguishes the keys and bed, B is the
            # material family. MultiMesh tint is deliberately disabled.
            vertex = (co.x,co.z,-co.y,ao,{"trough":0.,"key":.5}.get(kind,1.),float(kind=="concrete"))
            fields = (vertex,(u,v),(normal.x,normal.z,-normal.y))
            entry = []
            for stream,values in zip(streams,fields,strict=True):
                key = " ".join(fnum(f) for f in values)
                entry.append(str(stream.setdefault(key,len(stream)+1)))
            indices.append("/".join(entry))
        faces.append("f "+" ".join(indices))
    assert max(shade) > .8 and min(shade) >= 0.
    if name=="drain":
        assert min(shade) < .8, "empty contact bake"
    lines = ["# Xinhai / Blender 5.3.1 / metres / linear vertex AO and material tags", "o "+name]
    for stream,tag in zip(streams,("v","vt","vn"),strict=True):
        lines.extend(tag+" "+s for s in stream)
    lines.extend(faces)
    target = folder/(name+".obj")
    target.write_text("\n".join(lines)+"\n",encoding="ascii")
    print("XH_PART",name,len(faces),"faces",len(streams[0]),"points",min(shade),max(shade),flush=True)


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("out",type=Path)
    args = cli.parse_args(sys.argv[sys.argv.index("--")+1:])
    args.out.mkdir(exist_ok=True,parents=True)
    for name in ("kerb","drain","drain_far"):
        bake_part(args.out,name,name=="drain_far")


if __name__ == "__main__":
    main()
