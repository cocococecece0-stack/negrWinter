"""Bake only the reviewed district input set. Never run a device export or upload."""
import argparse
import hashlib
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
CODE = ["native/core/packs/"+name+".gd" for name in ("catalog","district","media_archive","plates","city_media")]
CODE += ["tools/packs/district_bake.gd","tools/packs/district_integrity.gd"]


TERRAIN=("aerial_grass_rock","aerial_rocks_02","brown_mud_rocks_01","gravel_ground_01","snow_field_aerial")


def surfaces():
    reviewed=json.loads((ROOT/"assets/country/provenance.json").read_text())["surfaces"]
    maps=[]
    credits=[]
    for stem in TERRAIN:
        row,=[r for r in reviewed if r["id"]==stem]
        if row["license"]!="CC0-1.0" or row["url"]!="https://polyhaven.com/a/"+stem or not row["authors"]:
            raise ValueError("check surface provenance: "+stem)
        credits.append(f"- {stem} by {', '.join(row['authors'])} ({row['license']}) {row['url']}")
        for suffix in ("Diffuse","nor_gl","arm"):
            leaf=stem+"_"+suffix+".jpg"
            path=Path("assets/country/biomes")/leaf
            if (ROOT/path).is_symlink() or hashlib.sha256((ROOT/path).read_bytes()).hexdigest()!=row["maps"][leaf]["sha256"]:
                raise ValueError("unreviewed surface: "+leaf)
            maps.append(path.as_posix())
    return tuple(maps), credits


def review():
    return json.loads((ROOT/"tools/packs/wave11_review.json").read_text())


def verify_inputs(rows):
    for name, digest in rows.items():
        path = ROOT/name
        if (not path.resolve().is_relative_to(ROOT) or path.is_symlink()
                or hashlib.sha256(path.read_bytes()).hexdigest()!=digest):
            raise ValueError("review required: "+name)


def reviewed_cities():
    reviewed = review()
    verify_inputs(reviewed["provenance"])
    names = []
    for group in reviewed["cities"].values():
        verify_inputs(group)
        names.extend(group)
    if len(set(names))!=17:
        raise ValueError("unexpected city media")
    credits = ["City textures. GPU conversion by Godot 4.7.2.",
               "Xinhai lock and inlay authored for negrWinter, docs/XINHAI_LOCK.md.",
               "Loom atlas from assets/xinhai_world/SOURCES.json. Poly Haven CC0 1.0.",
               "https://polyhaven.com/license"]
    for file in ("aurelia_art/sources","noctis/SOURCES","xinhai_world/SOURCES"):
        records = json.loads((ROOT/"assets"/(file+".json")).read_text())
        for key, item in records.get("assets",records).items():
            if file=="noctis/SOURCES" and key not in ("cobblestone_floor_07","monastery_stone_floor"):
                continue
            url = item.get("source",item.get("url"))
            if (url!="https://polyhaven.com/a/"+key or not item["authors"]
                    or item.get("license",records.get("license"))!="CC0-1.0"):
                raise ValueError("missing attribution: "+key)
            credits.append(f"- {key} by {', '.join(item['authors'])} (CC0-1.0) {url}")
    return tuple(names),credits


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",required=True,type=Path)
    parser.add_argument("--corridors",action="store_true")
    parser.add_argument("--cities",action="store_true",help="all six archives, including corridors")
    parser.add_argument("--profile",choices=("astc","bptc"),required=True)
    parser.add_argument("--host",default="test.invalid",help="reviewed static origin, without scheme")
    parser.add_argument("--key-id",default="offline",help="offline signing key identifier, not a key")
    parser.add_argument("--generation",type=int,default=1)
    args=parser.parse_args()
    args.corridors |= args.cities
    maps,credits=surfaces() if args.corridors else ((),[])
    sources=SOURCES+maps
    options=["--corridors"] if args.corridors else []
    if args.cities:
        added,notice=reviewed_cities()
        sources+=added
        credits+=notice
        options.append("--cities")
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
        for name in [*sources,*(s+".import" for s in sources)]:
            src=ROOT/name
            if src.is_symlink() or not src.is_file():
                raise ValueError(name)
            if name.endswith(".import") and re.search(r'^import_script/path="[^"]',src.read_text(),re.M):
                raise ValueError("external importer")
            (project/name).parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(src,project/name)

        def run(*cmd):
            result=subprocess.run([engine,"--headless",*cmd],env=env,cwd=project,
                                  stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                                  timeout=1200 if args.cities and cmd==("--import",) else 300,text=True)
            print(result.stdout,end="")
            if result.returncode or "ERROR:" in result.stdout:
                raise SystemExit("data bake failed")
            return re.sub(r"\x1b\[[0-9;]*m","",result.stdout)

        # The same quarantine checks as the device lane, with a distinct
        # namespace. Never restore the developer's .godot or editor metadata.
        tracked=[p.relative_to(project).as_posix() for p in project.rglob("*") if p.is_file()]
        editor_hash=cache.read_hash(Path(shutil.which(engine)).resolve())[0][1]
        # This exact editor pass bakes both GPU profiles. Only the isolated
        # 36-source view shares a receipt, never the profile-specific archives.
        scope="cities-astc+bptc" if args.cities else args.profile
        spec=cache.plan(project,tracked,["district",scope,editor_hash,VERSION])
        vault=out/("import-"+spec["key"])
        import_start=time.monotonic()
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
        print("DISTRICT_IMPORT_SECONDS",round(time.monotonic()-import_start,3))
        # Godot can rewrite detection flags while importing from this tiny
        # project. Key the recipe on the reviewed source settings in both
        # lanes. The derivative's digest and header are checked independently.
        for name in sources:
            shutil.copyfile(ROOT/(name+".import"),project/(name+".import"))
        for name in CODE:
            (project/name).parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(ROOT/name,project/name)
        for phase in ("bake","integrity"):
            if "DISTRICT_"+phase.upper() not in run("--script",f"tools/packs/district_{phase}.gd",
                                                     "--","--disposable","--ios" if args.profile=="astc" else "--pc",*options):
                raise SystemExit("missing "+phase)
        dest=out/args.profile
        payload=json.loads((dest/"payload.json").read_text())
        selected=json.loads((dest/"inputs.json").read_text())
        actual={item["source"] for pack in selected.values() for item in pack["inputs"].values()}
        if actual!={"res://"+s for s in sources} or payload["key_id"]!=args.key_id:
            raise SystemExit("input drift")
        if payload["generation"]!=args.generation or any(row["host"]!=args.host for row in payload["packs"]):
            raise SystemExit("input drift")
        shutil.copyfile(ROOT/"assets/transport/README.md",dest/"NOTICE.md")
        with (dest/"NOTICE.md").open("a") as notice:
            notice.write("\nMorozov snow colour and normals are original negrWinter work, "
                         "tools/bake_winter_surface.py. Converted by Godot to GPU blocks.\n")
            if credits:
                notice.write("\nPoly Haven 1K surfaces, converted to GPU blocks with mipmaps\n\n")
                notice.write("\n".join(credits)+"\n")
        for pack in payload["packs"]:
            print("DISTRICT_CONTENT",pack["id"],pack["bytes"],pack["sha256"])
        print("DISTRICT_LANE_PASS",args.profile,"sources",len(sources),"total_s",round(time.monotonic()-start,3))


if __name__=="__main__":
    main()
