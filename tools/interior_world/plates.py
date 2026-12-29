"""Pack existing CC0 photos without modifying their colour or normal convention."""
import json
import hashlib
import subprocess
from pathlib import Path
import sys

assets = Path(__file__).resolve().parents[2]/"assets"
dest = assets/"interior_world"
src = json.loads((assets/"streetside/SOURCES.json").read_text())
sources = {}
scans = dict(dark_wood="streets/",metal_plate_02="shipyard/",marble_01="streets/",denim_fabric="")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


for key in [*scans,"tea_set_01","ceramic_pot","wooden_hammer_01","wooden_candlestick",
            "adjustable_wrench","chinese_stool","chinese_tea_table","wooden_crate_02"]:
    record = json.loads((Path(sys.argv[1])/(key+".meta")).read_text())
    sources[key] = dict(page="https://polyhaven.com/a/"+key,authors=record["authors"],
                        files_hash=record["files_hash"],spdx="CC0-1.0",license="https://polyhaven.com/license",
                        sha256={})
    if key in src:
        sources[key].update(src[key])
for channel in ["diff","nor_gl","arm"]:
    args = ["montage"]
    for name,folder in scans.items():
        path = assets/f"{folder}{name}_{channel}_1k.jpg"
        if name=="denim_fabric" and channel=="arm":
            path = assets/"living/denim_arm.jpg"
        sources[name]["sha256"][str(path.relative_to(assets))] = digest(path)
        args += ["(",str(path),"-resize","504x504!","-virtual-pixel","tile","-set",
                 "option:distort:viewport","512x512-4-4","-distort","SRT","0","+repage",")"]
    subprocess.run(args+["-tile","2x2","-geometry","+0+0","-sampling-factor","4:4:4",
                         "-quality","95",str(dest/(channel+".jpg"))],check=True)
    imp = dest/(channel+".jpg.import")
    if not imp.exists():
        params = (assets/f"streets/dark_wood_{channel}_1k.jpg.import").read_text().split("[params]")[1]
        imp.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]'+params)
(dest/"SOURCES.json").write_text(json.dumps(sources,indent=2,ensure_ascii=False)+"\n")
