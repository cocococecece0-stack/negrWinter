"""Check the static quay export and embedded GPU inputs, without loading Blender."""

import argparse
import json
import struct
from pathlib import Path


def read_glb(file):
    raw = file.read_bytes()
    magic, version, size = struct.unpack_from("<4sII", raw)
    assert (magic, version, size) == (b"glTF", 2, len(raw))
    n, kind = struct.unpack_from("<II", raw, 12)
    assert kind == 0x4E4F534A
    scene = json.loads(raw[20 : 20 + n])
    length, kind = struct.unpack_from("<II", raw, 20 + n)
    assert kind == 0x004E4942 and 28 + n + length == size
    return scene, memoryview(raw)[28 + n :]


def check(file: Path, texture_limit: int):
    scene, binary = read_glb(file)
    assert len(scene["meshes"]) == 1 and len(scene["materials"]) == 1
    (primitive,) = scene["meshes"][0]["primitives"]
    assert primitive.get("mode", 4) == 4
    assert primitive["material"] == 0
    attributes = primitive["attributes"]
    assert {"TEXCOORD_0", "NORMAL", "POSITION"} <= attributes.keys()
    coords, normals, points = [
        scene["accessors"][attributes[k]] for k in ("TEXCOORD_0", "NORMAL", "POSITION")
    ]
    assert coords["count"] == normals["count"] == points["count"]
    assert coords["componentType"] == 5126 and coords["type"] == "VEC2"
    view = scene["bufferViews"][coords["bufferView"]]
    start = view.get("byteOffset", 0) + coords.get("byteOffset", 0)
    for vertex in range(coords["count"]):
        u, v = struct.unpack_from("<ff", binary, start + vertex * view.get("byteStride", 8))
        assert 0.0 <= u <= 1.0 and 0.0 <= v <= 1.0
    spans = [round(b - a, 4) for a, b in zip(points["min"], points["max"])]
    assert 1.95 < spans[0] < 2.02 and 0.1 < spans[1] < 0.20 and 3.0 < spans[2] < 3.12
    material = scene["materials"][0]
    model = material["pbrMetallicRoughness"]
    source = {}
    for key, slot in (
        ("color", model["baseColorTexture"]),
        ("normal", material["normalTexture"]),
        ("orm", model["metallicRoughnessTexture"]),
        ("ao", material["occlusionTexture"]),
    ):
        source[key] = scene["textures"][slot["index"]]["source"]
    assert source["orm"] == source["ao"] and len(set(source.values())) == 3
    assert len(scene["images"]) == 3
    sizes = {}
    for key in ("color", "normal", "orm"):
        image = scene["images"][source[key]]
        assert image["mimeType"] == "image/png" and "uri" not in image
        view = scene["bufferViews"][image["bufferView"]]
        offset = view.get("byteOffset", 0)
        assert bytes(binary[offset : offset + 8]) == b"\x89PNG\r\n\x1a\n"
        dimensions = struct.unpack_from(">II", binary, offset + 16)
        assert dimensions == (texture_limit, texture_limit), (key, dimensions)
        sizes[key] = dimensions[0]
    indices = scene["accessors"][primitive["indices"]]["count"]
    assert indices > 0 and indices % 3 == 0
    return dict(
        vertices=points["count"],
        triangles=indices // 3,
        metres=spans,
        textures=sizes,
        bytes=file.stat().st_size,
    )


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("assets", type=Path)
    args = cli.parse_args()
    report = {}
    for name, size in (("pc", 2048), ("mobile", 1024), ("mobile_far", 512)):
        report[name] = check(args.assets / (name + ".glb"), size)
        print(name, report[name])
    assert report["pc"]["triangles"] > report["mobile"]["triangles"] > report["mobile_far"]["triangles"]
    (args.assets / "export_check.json").write_text(json.dumps(report, indent=2) + "\n")
    print("PASS: Xinhai embedded PBR, metre scale, UV coverage and GLB budgets")


if __name__ == "__main__":
    main()
