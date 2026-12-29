"""Check the actual PR46 skinned exports and, optionally, their CC0 inputs."""
import hashlib
import json
from pathlib import Path
import struct
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/people_v4"


def verify(path, expected):
    assert hashlib.sha256(path.read_bytes()).hexdigest() == expected, path


def originals(raw, kit, bind):
    inputs = json.loads((OUT / "sources.json").read_text())
    old = json.loads((OUT / inputs["unchanged_inputs"]).read_text())
    new = inputs["additional_targets"]
    used = json.loads((bind / "sources.json").read_text())
    assert set(new).issubset(used)
    for name, sha in used.items():
        expected = new[name]["sha256"] if name in new else old["source_sha256"][name]
        assert sha == expected, name
        verify((kit if "/" in name else raw) / name, sha)
    for name, sha in inputs["eyes"]["selection"].items():
        verify(kit / name, sha)
    for pack in json.loads((OUT / "motion.json").read_text()):
        verify(raw / pack["file"], pack["sha256"])
    print(f"CC0 inputs verified: {len(used)} mesh/rig inputs, four iris maps, two motion libraries")


def inspect(path):
    blob = path.read_bytes()
    magic, version, length, size = struct.unpack_from("<4sIII", blob)
    assert magic == b"glTF" and version == 2 and len(blob) == length
    model = json.loads(blob[20:20+size])
    assert len(model["meshes"]) == len(model["skins"]) == 1
    primitive, = model["meshes"][0]["primitives"]
    assert primitive.get("mode", 4) == 4
    assert len(model["skins"][0]["joints"]) == 13

    def array(index):
        info = model["accessors"][index]
        view = model["bufferViews"][info["bufferView"]]
        assert not view.get("byteStride")
        dtype = {5121:"u1", 5123:"<u2", 5125:"<u4", 5126:"<f4"}[info["componentType"]]
        addr = 28 + size + view.get("byteOffset", 0) + info.get("byteOffset", 0)
        width = {"SCALAR":1, "VEC2":2, "VEC3":3, "VEC4":4}[info["type"]]
        return np.frombuffer(blob, dtype, info["count"] * width, addr).reshape(-1, width)

    data = {k: array(i) for k, i in primitive["attributes"].items()}
    assert all(np.isfinite(a).all() for a in data.values())
    assert np.allclose(np.linalg.norm(data["NORMAL"], axis=1), 1, atol=.002)
    assert np.allclose(data["WEIGHTS_0"].sum(axis=1), 1, atol=.001)
    assert data["WEIGHTS_0"].min() >= 0 and data["JOINTS_0"].max() < 13
    triangles = array(primitive["indices"]).reshape(-1, 3)
    p = data["POSITION"]
    assert triangles.max() < len(p)
    assert len(triangles) <= (11000 if path.parent.name == "mobile" else 26000)
    band = np.floor(data["TEXCOORD_0"][:, 0] / 2)
    assert np.all(np.ptp(band[triangles],axis=1) == 0), path
    expr = data["TEXCOORD_1"]
    assert expr.min() >= 0 and expr.max() <= 1
    assert np.allclose(expr[band == 4, 0], .25, atol=.001)
    assert not np.any(np.ptp(triangles,axis=1) == 0)
    return len(triangles)


if __name__ == "__main__":
    if len(sys.argv)>1:
        originals(*map(Path, sys.argv[1:]))
    for profile in ["mobile", "pc"]:
        counts = [inspect(OUT / profile / f"{i:02d}.glb") for i in range(17)]
        print(profile, len(counts), "triangle range", min(counts), max(counts))
    for tex in [OUT/"irises.jpg.import", *(ROOT/"assets/human_v3/maps").glob("*.import")]:
        config = tex.read_text()
        assert "path.astc=" in config and "path.bptc=" in config and "mipmaps/generate=true" in config, tex
    print("PASS export, bands, weights, normals, ASTC, BPTC and mipmaps")
