"""Per-object PR48 checks. The three source libraries intentionally share pivots."""
import json
import sys
from pathlib import Path

import bpy

game = Path(__file__).resolve().parents[2]
checks = game / ".agents/skills/blender-asset-qa/scripts"
if not (checks / "qa_check.py").exists():
    raise RuntimeError("Install the project skills from PR48 in the game checkout first")
sys.path.insert(0,str(checks))
import qa_check

assert bpy.app.version == (5,3,1)
folder = Path(sys.argv[sys.argv.index("--")+1]).resolve()
failed = []
inventory = {}
for profile in ["mobile","mobile_far","pc"]:
    bpy.ops.wm.open_mainfile(filepath=str(folder/(profile+".blend")),use_scripts=False)
    stats = {}
    for ob in bpy.context.scene.objects:
        # Thin labels and meter scales can be less than a millimetre apart.
        report = qa_check.run(objects=[ob.name],profile="game",eps=.0002)
        stats[ob.name] = report
        if not report["pass"] or report["skipped"]:
            failed.append((profile,ob.name,report["errors"],report["skipped"]))
        print("REVIEW",profile,ob.name,report["pass"],report["errors"],report["warnings"][:3])
        inventory.setdefault(ob.name,{})[profile] = report["objects"][ob.name]["tris"]
    (folder/(profile+".qa.json")).write_text(json.dumps(stats,default=str,indent=2))
for name,sizes in inventory.items():
    assert 0 < sizes["mobile_far"] <= sizes["mobile"] <= sizes["pc"], (name,sizes)
(folder/"triangles.json").write_text(json.dumps(inventory,indent=2,sort_keys=True))
if failed:
    raise RuntimeError(failed)
print("LIBRARY QA PASS",len(inventory),"models x 3 profiles")
