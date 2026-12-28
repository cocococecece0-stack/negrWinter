"""Compile cloud.sh GLBs to text meshes for Godot, without a second texture set.

The OBJ v-colour extension carries sRGB tint. Each 32 m UV strip selects one
finish in the local material. Preserve the metric derivatives, split normals
and winding of the exported triangles. The importer builds MikkTSpace tangents.
"""
from pathlib import Path
from struct import Struct, unpack_from
import json
import math
import re
import sys


def read_glb(path):
    data = path.read_bytes()
    assert unpack_from("<4sII", data) == (b'glTF',2,len(data))
    length,tag = unpack_from("<I4s",data,12)
    assert tag == b'JSON'
    gltf = json.loads(data[20:20+length])
    assert data[24+length:28+length] == b'BIN\x00'
    raw = memoryview(data)[28+length:]

    def field(index):
        a = gltf["accessors"][index]
        view = gltf["bufferViews"][a["bufferView"]]
        n = {"SCALAR":1,"VEC2":2,"VEC3":3}[a["type"]]
        fmt = Struct("<"+str(n)+{5121:"B",5123:"H",5125:"I",5126:"f"}[a["componentType"]])
        stride = view.get("byteStride",fmt.size)
        base = view.get("byteOffset",0)+a.get("byteOffset",0)
        return [fmt.unpack_from(raw,base+i*stride) for i in range(a["count"])]

    for node in gltf["nodes"]:
        if "mesh" not in node:
            continue
        assert not {"matrix","translation","rotation","scale"}.intersection(node), node
        verts, faces = [], []
        for prim in gltf["meshes"][node["mesh"]]["primitives"]:
            mat = gltf["materials"][prim["material"]]["name"]
            match = re.fullmatch(r"M(\d\d)_([a-f0-9]{6})",mat)
            assert match, mat
            finish,ink = match.groups()
            rgb = tuple(k/255 for k in bytes.fromhex(ink))
            attrs = prim["attributes"]
            base = len(verts)
            for pos,normal,uv in zip(*(field(attrs[k]) for k in ("POSITION","NORMAL","TEXCOORD_0")),strict=True):
                assert -16.<uv[0]<16. and abs(math.hypot(*normal)-1.)<.001
                assert all(math.isfinite(v) for v in (*pos,*uv,*normal))
                verts.append((pos+rgb, (32*int(finish)+16+uv[0],1.-uv[1]), normal))
            indices = [v[0]+base for v in field(prim["indices"])]
            assert len(indices)%3 == 0 and prim.get("mode",4)==4
            for j in range(0,len(indices),3):
                tri = indices[j:j+3]
                a,b,c = [verts[k][1] for k in tri]
                assert abs((b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1]))>1.e-11, node["name"]
                faces.append(tri)
        yield node["name"],verts,faces


def decimal(n):
    return "0" if abs(n)<.0000005 else f"{n:.6f}".rstrip("0").rstrip(".")


def write_obj(dest,name,vertices,triangles):
    # Index UVs and normals separately. Most stock uses just six normals.
    lines = ["# Morozov | Blender 5.3.1 | metres | tools/morozov_props/build.sh","o "+name]
    corners = [[] for _ in vertices]
    for column,tag in enumerate(["v","vt","vn"]):
        lut = {}
        for i,vertex in enumerate(vertices):
            key = " ".join(map(decimal,vertex[column]))
            if key not in lut:
                lut[key] = str(len(lut)+1)
                lines.append(tag+" "+key)
            corners[i].append(lut[key])
    corners = ["/".join(c) for c in corners]
    lines += ["f "+" ".join(corners[i] for i in face) for face in triangles]
    dest.mkdir(exist_ok=True,parents=True)
    recipe = dest/(name+".obj.import")
    if not recipe.exists():
        # Seed the importer for new models. Godot fills in paths and UIDs.
        recipe.write_text('[remap]\n\nimporter="wavefront_obj"\ntype="Mesh"\n\n'
                          '[params]\n\ngenerate_tangents=true\nforce_disable_mesh_compression=true\n')
    (dest/(name+".obj")).write_text("\n".join(lines)+"\n",encoding="ascii")


if __name__ == "__main__":
    source,destination = map(Path,sys.argv[1:])
    for profile in ("mobile","pc","mobile_far"):
        for name,verts,faces in read_glb(source/(profile+".glb")):
            write_obj(destination/profile,name,verts,faces)
            print(profile,name,len(verts),len(faces))
