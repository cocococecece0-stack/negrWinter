"""Run from the project root. Pass --cache after a Godot import for desktop and mobile."""
from pathlib import Path
from hashlib import sha256
import json
import re
import sys
from struct import unpack_from

root = Path("assets/country")
data = json.loads((root/"provenance.json").read_text())
size = 0
textures = 0

def verify(path, checksum):
    raw = path.read_bytes()
    assert sha256(raw).hexdigest() == checksum, path
    return raw

for category, folder in [("surfaces", "biomes"), ("scans", "field")]:
    for source in data[category]:
        assert source["authors"] and source["license"].startswith("CC0")
        maps = source.get("maps", source.get("derivatives"))
        assert set(Path(name).stem[len(source["id"])+1:] for name in maps) == {"Diffuse","nor_gl","arm"}
        for name, item in maps.items():
            path = root/folder/name
            size += len(verify(path, item["sha256"] if isinstance(item,dict) else item))
            params = Path(str(path)+".import").read_text()
            for flag in ["mipmaps/generate=true","compress/mode=2","compress/high_quality=true",
                         "process/normal_map_invert_y=false"]:
                assert flag in params, (name, flag)
            assert ("compress/normal_map=1" in params) == ("_nor_gl." in name), name
            formats = re.findall(r'^path\.(astc|bptc)="res://(.+)"', params, re.M)
            assert sorted(k for k, v in formats) == ["astc","bptc"], name
            if "--cache" in sys.argv:
                for fmt, cache in formats:
                    with open(cache,"rb") as f:
                        magic,w,h = unpack_from("<4s4xII", f.read(16))
                        assert magic == b"GST2" and w == h and w in (512,1024), (name,w,h,magic)
            textures += 1
for record in data["shared"].values():
    assert record["authors"] and record["license"] == "CC0-1.0"
    for name, checksum in record["maps"].items():
        verify(Path(name), checksum)
assert set(root.rglob("*.glb")) == {Path(p) for p in data["meshes"]}
for path, record in data["meshes"].items():
    raw = verify(Path(path), record["sha256"])
    assert Path(record["generator"]).is_file()
    size += len(raw)
    n, kind = unpack_from("<I4s", raw, 12)
    assert kind == b"JSON"
    info = json.loads(raw[20:20+n])
    assert not info.get("images")
    for mesh in info["meshes"]:
        for primitive in mesh["primitives"]:
            attr = set(primitive["attributes"])
            assert attr >= {"TEXCOORD_0","NORMAL","POSITION"}, path
            # sites.gd also verifies the actual generated tangent array in Godot.
            if "TANGENT" not in attr:
                assert "meshes/ensure_tangents=true" in Path(path+".import").read_text(), path
            if "field/" in path:
                assert "TANGENT" in attr, path
            else:
                assert "COLOR_0" in attr, path
for name, record in data["canopy"].items():
    size += len(verify(Path(name), record["sha256"]))
    for path, digest in record["sources"].items():
        verify(Path(path), digest)
    assert Path(record["generator"]).is_file()
    assert all(Path(reg).is_file() for reg in record["registers"])
    config = Path(name+".import").read_text()
    assert "mipmaps/generate=true" in config and "process/fix_alpha_border=true" in config
    formats = re.findall(r'^path\.(astc|bptc)="res://(.+)"', config, re.M)
    assert sorted(k for k, v in formats)==["astc","bptc"]
    if "--cache" in sys.argv:
        for _, cache in formats:
            with open(cache,"rb") as f:
                assert unpack_from("<4s4xII", f.read(16)) == (b"GST2",768,768)
print("COUNTRY PASS", textures, "maps,", len(data["canopy"]), "canopy atlases,", len(data["meshes"]), "GLBs,", size, "bytes including existing kits")
