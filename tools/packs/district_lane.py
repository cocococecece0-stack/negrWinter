"""Bake only the reviewed district input set. Never run a device export or upload."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools/release"))
import iphone_cache as cache

VERSION = "4.7.2.stable.official.ed1daf0bf"
SOURCES = ("assets/transport/door.ogg","assets/transport/service_mobile.glb",
           "assets/morozov/windcrust_diff_1k.jpg","assets/morozov/windcrust_nor_gl_1k.jpg")
CODE = ["native/core/packs/"+name+".gd" for name in ("catalog","district","media_archive","plates")]
CODE += ["tools/packs/district_bake.gd","tools/packs/district_integrity.gd"]


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",required=True,type=Path)
    parser.add_argument("--profile",choices=("astc","bptc"),required=True)
    parser.add_argument("--host",default="test.invalid",help="reviewed static origin, without scheme")
    parser.add_argument("--key-id",default="offline",help="offline signing key identifier, not a key")
    parser.add_argument("--generation",type=int,default=1)
    args=parser.parse_args()
    if (not re.fullmatch(r"[a-z0-9.-]{1,253}",args.host) or "." not in args.host
            or not all(re.fullmatch(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?",label) for label in args.host.split("."))
            or not re.fullmatch(r"[a-z0-9_-]{1,48}",args.key_id) or not 1<=args.generation<=2147483647):
        parser.error("invalid origin, identifier or generation")
    out=args.out.resolve()
    if out==ROOT or ROOT in out.parents:
        parser.error("output directory must be external")
    out.mkdir(parents=True,exist_ok=True)
    if any(p.is_symlink() for p in out.rglob("*")):
        parser.error("linked cache refused")
    engine=os.environ.get("GODOT","godot")
    if subprocess.check_output([engine,"--version"],text=True).strip()!=VERSION:
        parser.error("editor version")
    start=time.monotonic()
    with tempfile.TemporaryDirectory(prefix="district-import-") as folder:
        project=Path(folder)/"extract"
        project.mkdir()
        env=dict(os.environ,NW_PACK_OUT=str(out),NW_ORIGIN=args.host,NW_KEY_ID=args.key_id,
                 NW_GENERATION=str(args.generation),XDG_DATA_HOME=folder,XDG_CONFIG_HOME=folder,
                 XDG_CACHE_HOME=folder,HOME=folder)
        lines=(ROOT/"project.godot").read_text().splitlines()
        version,=[line for line in lines if line.startswith("config/version=")]
        config=[line for line in lines if line.startswith(("renderer/rendering_method","textures/vram_compression/"))]
        if "textures/vram_compression/import_etc2_astc=true" not in config:
            parser.error("missing Mobile profile")
        (project/"project.godot").write_text("\n".join(["config_version=5","[application]",version,
            "[rendering]",*config,""]))
        for name in [*SOURCES,*(s+".import" for s in SOURCES)]:
            src=ROOT/name
            if src.is_symlink() or not src.is_file():
                raise ValueError(name)
            if name.endswith(".import") and re.search(r'^import_script/path="[^"]',src.read_text(),re.M):
                raise ValueError("external importer")
            (project/name).parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(src,project/name)

        def run(*cmd):
            result=subprocess.run([engine,"--headless",*cmd],env=env,cwd=project,
                                  stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=300,text=True)
            print(result.stdout,end="")
            if result.returncode or "ERROR:" in result.stdout:
                raise SystemExit("data bake failed")
            return re.sub(r"\x1b\[[0-9;]*m","",result.stdout)

        # The same quarantine checks as the device lane, with a distinct
        # namespace. Never restore the developer's .godot or editor metadata.
        tracked=[p.relative_to(project).as_posix() for p in project.rglob("*") if p.is_file()]
        editor_hash=cache.read_hash(Path(shutil.which(engine)).resolve())[0][1]
        spec=cache.plan(project,tracked,["district",args.profile,editor_hash,VERSION])
        vault=out/("import-"+spec["key"])
        try:
            size=cache.restore(project,vault,spec)
        except cache.MISS:
            if "[ DONE ] loading_editor_layout" not in run("--import"):
                raise SystemExit("incomplete import")
            if not vault.exists():
                cache.stage(project,vault,spec)
            print("DISTRICT_IMPORT cold")
        else:
            print("DISTRICT_IMPORT verified",size,"bytes, editor skipped")
        # Godot can rewrite detection flags while importing from this tiny
        # project. Key the recipe on the reviewed source settings in both
        # lanes. The derivative's digest and header are checked independently.
        for name in SOURCES:
            shutil.copyfile(ROOT/(name+".import"),project/(name+".import"))
        for name in CODE:
            (project/name).parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(ROOT/name,project/name)
        for phase in ("bake","integrity"):
            if "DISTRICT_"+phase.upper() not in run("--script",f"tools/packs/district_{phase}.gd",
                                                     "--","--disposable","--ios" if args.profile=="astc" else "--pc"):
                raise SystemExit("missing "+phase)
        dest=out/args.profile
        payload=json.loads((dest/"payload.json").read_text())
        selected=json.loads((dest/"inputs.json").read_text())
        actual={item["source"] for pack in selected.values() for item in pack["inputs"].values()}
        if actual!={"res://"+s for s in SOURCES} or payload["key_id"]!=args.key_id:
            raise SystemExit("input drift")
        if payload["generation"]!=args.generation or any(row["host"]!=args.host for row in payload["packs"]):
            raise SystemExit("input drift")
        shutil.copyfile(ROOT/"assets/transport/README.md",dest/"NOTICE.md")
        with (dest/"NOTICE.md").open("a") as notice:
            notice.write("\nMorozov snow colour and normals are original negrWinter work, "
                         "tools/bake_winter_surface.py. Converted by Godot to GPU blocks.\n")
        print("DISTRICT_LANE_PASS",args.profile,"sources",len(SOURCES),"total_s",round(time.monotonic()-start,3))


if __name__=="__main__":
    main()
