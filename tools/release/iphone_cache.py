"""Optional exact-input cache for a trusted disposable macOS checkout.

Only named Godot derivatives and their receipts enter the cache. Editor state,
UID registry, code, profiles and tracked sidecars are never restored from it.
"""
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess as sp
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
VERSION = "4.7.2.stable.official.ed1daf0bf"
FORMAT = "device-import-v1"
MAX_BYTES = 2500 * 1024**2
INDEX = "receipts.json"
REGENERATE = {"assets/country/rock_face_03_nor_gl.jpg"}
PIN = "tools/release/templates.sha256"
PINS = [PIN, "tools/release/install.sh", "tools/release/iphone_cache.py"]
SPECIAL = (".import", ".gdignore", ".tres", ".tscn", ".res", ".scn", ".gdshader",
           ".gdshaderinc", ".gdextension", ".blend", ".gltf", ".bin", ".glb", ".obj",
           ".jpg", ".jpeg", ".png", ".hdr", ".exr", ".webp", ".svg", ".ttf", ".wav",
           ".mp3", ".ogg", ".otf", ".bmp", ".tga", ".dds", ".fbx", ".mtl")
TYPES = {"texture": (".ctex",), "2d_array_texture": (".ctexarray",),
         "scene": (".scn",), "font_data_dynamic": (".fontdata",), "wav": (".sample",),
         "oggvorbisstr": (".oggvorbisstr",), "wavefront_obj": (".mesh",), "mp3": (".mp3str",)}
MISS = (ValueError, OSError, UnicodeError, TypeError, KeyError, RecursionError)


def need(condition, why):
    if not condition:
        raise ValueError(why)


def read_hash(path, joint=None, source=False):
    need(not path.is_symlink() and path.is_file(), "missing or linked input")
    size = path.stat().st_size
    sha = hashlib.sha256()
    legacy = hashlib.md5(usedforsecurity=False) if source else None  # Godot .md5 compatibility
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024**2), b""):
            sha.update(block)
            if legacy is not None:
                legacy.update(block)
            if joint is not None:
                joint.update(block)
    return [size, sha.hexdigest()], legacy.hexdigest() if legacy else ""


def mapping(path, text):
    def field(key):
        match = re.findall('^'+key+'="([^"\n]+)"$', text, re.M)
        need(len(match)==1, "ambiguous import metadata")
        return match[0]
    source = "res://"+path
    uid = field("uid")
    kind = field("importer")
    need(kind in TYPES and re.fullmatch("uid://[a-z0-9]+",uid), "unknown importer/UID")
    need(field("source_file")==source, "wrong source mapping")
    prefix = Path(path).name+"-"+hashlib.md5(source.encode(),usedforsecurity=False).hexdigest()
    dest = re.findall(r'^path(?:\.[^=\n]+)?="res://\.godot/imported/([^"/\\]+)"$',text,re.M)
    listed = re.findall(r"^dest_files=(.*)$",text,re.M)
    need(dest and len(dest)==len(set(dest)) and len(listed)==1, "empty/duplicate output mapping")
    # Godot 4.7.2 lists the Wavefront mesh twice and hashes it twice.
    expected=["res://.godot/imported/"+n for n in dest]
    actual=json.loads(listed[0])
    if kind=="wavefront_obj" and len(dest)==1 and actual==expected*2:
        dest*=2
    else:
        need(actual==expected,"wrong dest_files")
    for name in dest:
        need(name.startswith(prefix+".") and name.endswith(TYPES[kind]),"wrong output mapping")
    return uid, prefix+".md5", dest


def plan(root, tracked, toolchain):
    tracked=set(tracked)
    digest=hashlib.sha256()
    rows={}
    ids=set()
    sources={p[:-7] for p in tracked if p.endswith(".import")}
    need(sources and "project.godot" in tracked, "no import graph")
    need(sources.issubset(tracked), "untracked or deleted source")
    for name in sorted(tracked):
        if not (name in sources or name in PINS or name in ("project.godot","export_presets.cfg")
                or name.startswith(("assets/","addons/")) or name.lower().endswith(SPECIAL)):
            continue
        path=root/name
        info, legacy=read_hash(path,source=name in sources)
        digest.update(json.dumps([name,info],ensure_ascii=True).encode()+b"\n")
        if name not in sources:
            continue
        uid, receipt, dest=mapping(name, Path(str(path)+".import").read_text())
        need(uid not in ids,"duplicate import UID")
        ids.add(uid)
        # Never cache excluded recordings or the autodetected normal remap.
        if name.lower().endswith(".mp3") or name in REGENERATE:
            continue
        need(receipt not in rows,"duplicate receipt")
        rows[receipt]=[uid,legacy,dest]
    digest.update(json.dumps([FORMAT,VERSION,toolchain],sort_keys=True).encode())
    return {"key":FORMAT+"-"+digest.hexdigest(),"rows":rows}


def manifest(base, spec, exact, limit=MAX_BYTES):
    need(base.is_dir() and not base.is_symlink(),"missing cache directory")
    records={}
    total=0
    for receipt, (uid, source, dest) in spec["rows"].items():
        data=base/receipt
        need(not data.is_symlink() and data.is_file() and data.stat().st_size<512,"missing receipt")
        joint=hashlib.md5(usedforsecurity=False)
        for name in [*dest, receipt]:
            file=base/name
            need(not file.is_symlink() and file.is_file(),"missing derivative")
            size=file.stat().st_size
            if name not in records:
                total+=size
            need(0<size and total<=limit,"empty file or cache over quota")
            info,_=read_hash(file,None if name==receipt else joint)
            records[name]=info
        need(data.read_text().split()==[f'source_md5="{source}"',f'dest_md5="{joint.hexdigest()}"'],
             "Godot receipt mismatch")
    if exact:
        need(set(p.name for p in base.iterdir())==set(records),"unexpected cached file")
    return {"key":spec["key"],"files":records,"mappings":spec["rows"],"bytes":total}


def stage(root, target, spec, limit=MAX_BYTES):
    origin=root/".godot/imported"
    data=manifest(origin,spec,False,limit)
    need(not target.exists() and not target.is_symlink(),"occupied cache staging path")
    target.mkdir()
    (target/"imported").mkdir()
    for name in data["files"]:
        shutil.copyfile(origin/name,target/"imported"/name)
    (target/INDEX).write_text(json.dumps(data,separators=(",",":")))
    return data["bytes"]


def restore(root, source, spec):
    need(not source.is_symlink() and source.is_dir(),"no exact cache")
    need(set(p.name for p in source.iterdir())=={"imported",INDEX},"foreign metadata")
    index=source/INDEX
    need(not index.is_symlink() and index.is_file() and index.stat().st_size<8*1024**2,"bad index")
    saved=json.loads(index.read_text())
    need(isinstance(saved,dict) and saved.get("key")==spec["key"],"stale key")
    need(saved.get("mappings")==spec["rows"],"UID/mapping changed")
    need(manifest(source/"imported",spec,True)==saved,"cache checksum mismatch")
    # Never overlay an existing project cache. Publish the validated directory in one rename.
    need(not (root/".godot").exists() and not (root/".godot").is_symlink(),"dirty destination")
    with tempfile.TemporaryDirectory(dir=root,prefix=".verified-") as tmp:
        dest=Path(tmp)/"new"
        shutil.copytree(source/"imported",dest/"imported")
        need(manifest(dest/"imported",spec,True)==saved,"staging copy mismatch")
        dest.rename(root/".godot")
    return saved["bytes"]


def inventory():
    sha=sp.check_output(["git","rev-parse","HEAD"],text=True).strip()
    need(sha==os.environ["EXPECT"] and re.fullmatch("[a-f0-9]{40}",sha),"unexpected checkout")
    sp.run(["git","diff","--quiet","HEAD","--"],check=True)
    need(sp.check_output(["godot","--version"],text=True).strip()==VERSION,"unexpected editor")
    archive=Path(os.environ["XDG_DATA_HOME"])/"godot/export_templates/4.7.2.stable/ios.zip"
    template=read_hash(archive)[0][1]
    need(template+"  ios.zip" in (ROOT/PIN).read_text().splitlines(),"unexpected template")
    files=sp.check_output(["git","ls-files","-z"],text=True).rstrip("\0").split("\0")
    return plan(ROOT,files,[platform.system(),platform.release().split(".")[0],platform.machine(),
                            os.environ["RUNNER_OS"],os.environ["RUNNER_ARCH"],template])


def note(line):
    print("IMPORT",line,flush=True)
    with open(os.environ["GITHUB_STEP_SUMMARY"],"a") as output:
        print("* Import",line,file=output)


def gates(label):
    for step,argv in (("import",["gate.py","import"]),("audit",["audit.py"])):
        start=time.monotonic()
        result=sp.run([sys.executable,"tools/release/"+argv[0],*argv[1:]])
        note(f"{label} {step} exit={result.returncode} seconds={time.monotonic()-start:.3f}")
        if result.returncode:
            return result.returncode
    return 0


def run_lane(spec, cache, hit):
    need(not Path(".godot").exists() and not Path(".godot").is_symlink(),"nonempty checkout")
    if hit:
        try:
            size=restore(ROOT,cache,spec)
        except MISS as err:
            note("rejected cache, clean fallback ("+type(err).__name__+")")
        else:
            note(f"verified warm bytes={size}")
            sidecars={p:p.read_bytes() for p in ROOT.rglob("*.import") if ".godot" not in p.parts}
            rc=gates("warm")
            if not rc:
                return 0
            # Preserve the failed gate log. Only our newly created import tree may be removed.
            note("warm gate failed, retrying both gates cold")
            logs=Path("build/qa/import")
            if logs.is_dir():
                logs.rename(logs.with_name("warm-failed"))
            shutil.rmtree(ROOT/".godot")
            for path,original in sidecars.items():
                if not path.is_symlink() and path.read_bytes()!=original:
                    path.write_bytes(original)
    rc=gates("cold")
    if rc==0 and not hit and not cache.exists():
        try:
            size=stage(ROOT,cache,spec)
            note(f"staged bytes={size}")
            with open(os.environ["GITHUB_OUTPUT"],"a") as out:
                print("save_cache=true",file=out)
        except MISS as err:
            note("skip cache publication ("+type(err).__name__+")")
    return rc


def main():
    os.chdir(ROOT)
    mode=sys.argv[1]
    if mode not in ("plan","run"):
        raise SystemExit("expected plan or run")
    try:
        spec=inventory()
    except MISS as err:
        note("cache unavailable ("+type(err).__name__+"), using the clean lane")
        return 0 if mode=="plan" else gates("cold")
    if mode=="plan":
        with open(os.environ["GITHUB_OUTPUT"],"a") as out:
            print("key="+spec["key"],file=out)
        note(spec["key"]+" for "+os.environ["EXPECT"])
        return 0
    if not spec["key"]==os.environ["CACHE_KEY"]:
        note("inputs changed, clean import only")
        return gates("cold")
    return run_lane(spec,Path(os.environ["RUNNER_TEMP"])/"winter-import",os.environ.get("CACHE_HIT")=="true")


if __name__=="__main__":
    sys.exit(main())
