"""Run from the extracted CARLA sample root. No source files enter res://."""
import hashlib
import json
from pathlib import Path

from pxr import Usd, UsdGeom, Gf

for row in Path(__file__).with_name("coupe.sha256").read_text().splitlines():
    digest, filename = row.split(maxsplit=1)
    assert hashlib.sha256(Path(filename).read_bytes()).hexdigest() == digest
scene = Usd.Stage.Open("vehicles/vehicle.mercedes.coupe_2020/vehicle.mercedes.coupe_2020.usda")
assert UsdGeom.GetStageMetersPerUnit(scene) == 1
cache = UsdGeom.XformCache()
records = []
for node in scene.Traverse():
    if not node.IsA(UsdGeom.Mesh):
        continue
    mesh = UsdGeom.Mesh(node)
    if not mesh.GetPointsAttr().Get():
        continue
    transform = cache.GetLocalToWorldTransform(node)
    normal_basis = transform.GetInverse().GetTranspose()
    st = UsdGeom.PrimvarsAPI(node).GetPrimvar("st")
    assert set(mesh.GetFaceVertexCountsAttr().Get()) == {3}
    records.append(dict(
        points=[list(transform.Transform(Gf.Vec3d(p))) for p in mesh.GetPointsAttr().Get()],
        indices=list(mesh.GetFaceVertexIndicesAttr().Get()),
        normals=[list(normal_basis.TransformDir(Gf.Vec3d(n)).GetNormalized()) for n in mesh.GetNormalsAttr().Get()],
        n_mode=str(mesh.GetNormalsInterpolation()),
        uv=list(map(list, st.ComputeFlattened())), uv_mode=str(st.GetInterpolation())))
assert len(records) == 26 and sum(len(r["indices"]) for r in records) == 116746 * 3
Path("sample-geometry.json").write_text(json.dumps(records))
