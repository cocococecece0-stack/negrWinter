"""Optional scoped import cache for a trusted disposable macOS checkout.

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
FORMAT = "device-import-v3"
# Only standalone image/audio derivatives can cross an input change. No
# scenes, scripts, editor caches or untracked resource dependencies.
LEAVES = (".jpg",".png",".jpeg",".ogg",".wav",".webp",".svg")
MAX_BYTES = 2500 * 1024**2
INDEX = "receipts.json"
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


def leaf_digest(root, sources, name, config, dest, sha):
    """Only audited texture/audio importers may cross an exact-key miss."""
    if not name.lower().endswith(LEAVES):
        return None
    if not all(item.endswith((".ctex",".ctexarray",".oggvorbisstr",".sample")) for item in dest):
        return None
    # A 2d_array_texture slices ONE source grid. It is not a collection
    # of separately imported images. Unknown external dependencies stay cold.
    _, _, params = config.partition("[params]")
    match = re.findall(r'^roughness/src_normal="([^"]*)"$',params,re.M)
    if len(match)>1:
        return None
    normal = match[0] if match else ""
    rest = re.sub(r'^roughness/src_normal="[^"]*"$',"",params,flags=re.M)
    if "://" in rest or re.search(r'^roughness/src_normal\s*=',rest,re.M):
        return None
    if not normal:
        return sha
    dep = normal.removeprefix("res://")
    need(dep != normal and dep in sources and dep != name,"invalid normal dependency")
    # Godot's receipt hashes the primary input, not the roughness normal.
    # Changes to either image invalidate the derivative without touching
    # other textures. All .import settings are already in the family key.
    normal_hash=read_hash(root/dep)[0][1]
    return hashlib.sha256(json.dumps([sha,dep,normal_hash]).encode()).hexdigest()


def plan(root, tracked, toolchain):
    tracked=set(tracked)
    digest=hashlib.sha256()
    leaves={}
    rows={}
    ids=set()
    sources={p[:-7] for p in tracked if p.endswith(".import")}
    need(sources and "project.godot" in tracked, "no import graph")
    need(sources.issubset(tracked), "untracked or deleted source")
    # New editor scripts can change arbitrary import dependencies. Fall
    # back to the clean lane until any such importer gets its own policy.
    for name in tracked:
        if name.endswith(".gd"):
            script=root/name
            need(not script.is_symlink() and not re.search(
                rb"(?m)^\s*(?:@tool\b|extends\s+Editor(?:Import|ScenePostImport|Plugin))",script.read_bytes()),
                "custom importer")
    for name in sorted(tracked):
        if not (name in sources or name in PINS or name in ("project.godot","export_presets.cfg")
                or name.startswith(("assets/","addons/")) or name.lower().endswith(SPECIAL)):
            continue
        path=root/name
        info, legacy=read_hash(path,source=name in sources)
        if name not in sources:
            digest.update(json.dumps([name,info],ensure_ascii=True).encode()+b"\n")
            continue
        config=Path(str(path)+".import").read_text()
        need(not re.search(r'^import_script/path="[^"]',config,re.M),"custom import script")
        uid, receipt, dest=mapping(name,config)
        leaf=leaf_digest(root,sources,name,config,dest,info[1])
        digest.update(json.dumps([name,None if leaf else info],ensure_ascii=True).encode()+b"\n")
        if leaf:
            leaves[receipt]=leaf
        need(uid not in ids,"duplicate import UID")
        ids.add(uid)
        # Never cache excluded recordings.
        if name.lower().endswith(".mp3"):
            continue
        need(receipt not in rows,"duplicate receipt")
        rows[receipt]=[uid,legacy,dest]
    digest.update(json.dumps([FORMAT,VERSION,toolchain],sort_keys=True).encode())
    family=FORMAT+"-"+digest.hexdigest()+"-"
    return {"key":leaf_key(family,leaves),"family":family,"leaves":leaves,"rows":rows}


def leaf_key(family, leaves):
    return family+hashlib.sha256(json.dumps(leaves,sort_keys=True).encode()).hexdigest()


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
    return {"key":spec["key"],"leaves":spec["leaves"],"files":records,"mappings":spec["rows"],"bytes":total}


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


def restore(root, source, spec, matched=None, *, verified=None):
    need(not source.is_symlink() and source.is_dir(),"no exact cache")
    need(set(p.name for p in source.iterdir())=={"imported",INDEX},"foreign metadata")
    index=source/INDEX
    need(not index.is_symlink() and index.is_file() and index.stat().st_size<8*1024**2,"bad index")
    saved=json.loads(index.read_text())
    need(isinstance(saved,dict) and saved.get("key")== (matched or spec["key"]),"stale key")
    selection=spec
    prior=spec
    if matched and matched!=spec["key"]:
        leaves=saved.get("leaves")
        mappings=saved.get("mappings")
        need(isinstance(leaves,dict) and leaves.keys()==spec["leaves"].keys()
             and isinstance(mappings,dict) and mappings.keys()==spec["rows"].keys(),"input set changed")
        need(all(isinstance(v,str) and re.fullmatch("[a-f0-9]{64}",v) for v in leaves.values())
             and matched==leaf_key(spec["family"],leaves),"foreign cache scope")
        # Do not read a single pathname from cached metadata. Rebuild the
        # previous mapping from this checkout and the old source receipt.
        rows=spec["rows"].copy()
        keep={}
        for receipt, old in leaves.items():
            if old==spec["leaves"][receipt]:
                keep[receipt]=rows[receipt]
                continue
            row=mappings[receipt]
            need(isinstance(row,list) and len(row)==3 and isinstance(row[1],str)
                 and re.fullmatch("[0-9a-f]{32}",row[1]),"bad prior receipt")
            uid,_,dest=rows[receipt]
            rows[receipt]=[uid,row[1],dest]
        need(keep,"no reusable leaves")
        prior=dict(spec,key=matched,leaves=leaves,rows=rows)
        selection=dict(spec,rows=keep)
    need(saved.get("mappings")==prior["rows"],"UID/mapping changed")
    need(manifest(source/"imported",prior,True)==saved,"cache checksum mismatch")
    # Never overlay an existing project cache. Publish the validated directory in one rename.
    need(not (root/".godot").exists() and not (root/".godot").is_symlink(),"dirty destination")
    with tempfile.TemporaryDirectory(dir=root,prefix=".verified-") as tmp:
        dest=Path(tmp)/"new"
        (dest/"imported").mkdir(parents=True)
        for receipt,(_,_,outputs) in selection["rows"].items():
            for filename in {receipt,*outputs}:
                shutil.copyfile(source/"imported"/filename,dest/"imported"/filename)
        confirmed=manifest(dest/"imported",selection,True)
        need(all(saved["files"][name]==info for name,info in confirmed["files"].items()),"staging copy mismatch")
        dest.rename(root/".godot")
    if verified is not None:
        verified.update(confirmed["files"])
    return confirmed["bytes"]


def trusted(env):
    return (bool(re.fullmatch("[0-9a-f]{40}",env.get("EXPECT","")))
            and bool(env.get("GITHUB_REPOSITORY"))
            and env.get("GITHUB_EVENT_NAME")=="workflow_dispatch"
            and env.get("GITHUB_REF_PROTECTED")=="true"
            and env.get("GITHUB_REF","").startswith("refs/heads/")
            and env.get("GITHUB_SHA")==env.get("EXPECT")
            and env.get("GITHUB_WORKFLOW_REF")==env.get("GITHUB_REPOSITORY","")+
            "/.github/workflows/unsigned-ipa.yml@"+env.get("GITHUB_REF",""))


WORKFLOW_SHA256 = "7b03d2f3fa4c330801b966fd0efac8dd0d031ae0b9cab3edb24b9176f02dced4"


def device_toolchain(system, machine, env, xcode, platform_path, sdk, sdk_build):
    # The marketing version can remain unchanged between two SDK builds.
    need(system=="Darwin" and env.get("RUNNER_OS")=="macOS" and
         {"x86_64":"X64", "arm64":"ARM64"}.get(machine, "")==env.get("RUNNER_ARCH")
         and machine in ("arm64","x86_64"), "runner architecture")
    need(xcode.splitlines()==["Xcode 26.3","Build version 17C529"], "unreviewed Xcode")
    need(platform_path=="/Applications/Xcode_26.3.app/Contents/Developer/Platforms/iPhoneOS.platform"
         and re.fullmatch(r"26\.\d+(\.\d+)?",sdk) and re.fullmatch(r"\d+[A-Z]\d+[a-z]?",sdk_build),
         "unexpected iphoneos SDK")
    return [xcode,platform_path,sdk,sdk_build]


def inventory():
    need(trusted(os.environ),"protected exact manual ref required")
    sha=sp.check_output(["git","rev-parse","HEAD"],text=True).strip()
    need(sha==os.environ["EXPECT"] and re.fullmatch("[a-f0-9]{40}",sha),"unexpected checkout")
    sp.run(["git","diff","--quiet","HEAD","--"],check=True)
    need(sp.check_output(["godot","--version"],text=True).strip()==VERSION,"unexpected editor")
    need(read_hash(ROOT/".github/workflows/unsigned-ipa.yml")[0][1]==WORKFLOW_SHA256,
         "workflow changed, review cache policy")
    def device_info(*args):
        return sp.check_output(args,text=True).strip()
    sdk=device_toolchain(platform.system(),platform.machine(),os.environ,device_info("xcodebuild","-version"),
                         *(device_info("xcrun","--sdk","iphoneos","--show-sdk-"+key)
                           for key in ("platform-path","version","build-version")))
    note("iphoneos SDK "+sdk[2]+" build "+sdk[3])
    archive=Path(os.environ["XDG_DATA_HOME"])/"godot/export_templates/4.7.2.stable/ios.zip"
    template=read_hash(archive)[0][1]
    need(template+"  ios.zip" in (ROOT/PIN).read_text().splitlines(),"unexpected template")
    files=sp.check_output(["git","ls-files","-z"],text=True).rstrip("\0").split("\0")
    return plan(ROOT,files,[platform.system(),platform.release().split(".")[0],platform.machine(),
                            os.environ["RUNNER_OS"],os.environ["RUNNER_ARCH"],template,
                            "iphoneos/mobile/astc",os.environ["GITHUB_WORKFLOW_REF"],
                            read_hash(Path(shutil.which("godot")).resolve())[0][1],
                            *sdk])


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


def sidecars(root):
    result={}
    for path in root.rglob("*.import"):
        rel=path.relative_to(root)
        if ".godot" in rel.parts:
            continue
        need(not path.is_symlink() and path.is_file(),"linked or missing sidecar")
        result[rel.as_posix()]=path.read_bytes()
    return result


# 4.7.2 drops these exact, newer editor defaults when it reimports a
# source. No wildcarded UID, remap, dependency, non-default or added value.
OMITTED_DEFAULTS={
    'importer="scene"': {"mesh_library/create_categories_from_hierarchy=false"},
    'importer="texture"': {"compress/high_quality_mode=0",
                           "mipmaps/preserve_alpha_test_coverage=false",
                           "mipmaps/alpha_test_threshold=0.5"},
}


def expected_rewrite(name, before, after):
    if before==after:
        return True
    old=before.decode()
    new=after.decode()
    header,sep,params=old.partition("[params]\n")
    if not sep:
        return False
    for importer,defaults in OMITTED_DEFAULTS.items():
        if importer in header.splitlines():
            kept=[line for line in params.splitlines(keepends=True)
                  if line.rstrip("\n") not in defaults or line in new.splitlines(keepends=True)]
            return header+sep+"".join(kept)==new
    return False


def unexpected_drift(before,after):
    changed=set(before)^set(after)
    for name in before.keys() & after.keys():
        if not expected_rewrite(name,before[name],after[name]):
            changed.add(name)
    return sorted(changed)


def rollback_sidecars(root, before):
    # Only this disposable CI checkout may be restored after a failed warm
    # import. Don't follow symlinks or allow newly created remaps to survive.
    after=sidecars(root)
    for name in after.keys()-before.keys():
        (root/name).unlink()
    for name,data in before.items():
        if data!=after.get(name):
            (root/name).write_bytes(data)


def verified_products(root, files):
    for name,expected in files.items():
        need(read_hash(root/".godot"/"imported"/name)[0]==expected,
             "editor replaced verified derivative")


def run_lane(spec, cache, matched):
    need(not Path(".godot").exists() and not Path(".godot").is_symlink(),"nonempty checkout")
    before=sidecars(ROOT)
    if matched:
        try:
            verified={}
            size=restore(ROOT,cache,spec,matched,verified=verified)
        except MISS as err:
            note("rejected cache, clean fallback ("+type(err).__name__+")")
        else:
            partial=matched!=spec["key"]
            note(f"verified {'partial' if partial else 'exact'} bytes={size}")
            rc=gates("warm")
            if not rc:
                drift=unexpected_drift(before,sidecars(ROOT))
                if drift:
                    note(f"unexpected warm sidecars={len(drift)}, quarantine")
                    rc=1
                try:
                    verified_products(ROOT,verified)
                except MISS as err:
                    note(f"changed warm output ({type(err).__name__})")
                    rc=1
            if not rc:
                if partial:
                    # Keep the cache action path identical on restore/save.
                    try:
                        cache.rename(cache.with_name("winter-prior"))
                    except OSError:
                        note("quarantine busy, skipping cache publication")
                        return 0
                    publish(cache,spec)
                return 0
            # Preserve the failed gate log. Only our newly created import tree may be removed.
            note("warm gate failed, retrying both gates cold")
            logs=Path("build/qa/import")
            if logs.is_dir():
                logs.rename(logs.with_name("warm-failed"))
            shutil.rmtree(ROOT/".godot")
            rollback_sidecars(ROOT,before)
    rc=gates("cold")
    if rc==0 and not matched and not cache.exists():
        drift=unexpected_drift(before,sidecars(ROOT))
        if drift:
            note(f"cold import changed {len(drift)} unexpected sidecars, no publication")
        else:
            publish(cache,spec)
    return rc


def publish(cache,spec):
    try:
        size=stage(ROOT,cache,spec)
        note(f"staged bytes={size}")
        with open(os.environ["GITHUB_OUTPUT"],"a") as out:
            print("save_cache=true",file=out)
    except MISS as err:
        note("skip cache publication ("+type(err).__name__+")")


def main():
    os.chdir(ROOT)
    mode=sys.argv[1]
    if mode not in ("plan","run"):
        raise SystemExit("expected plan or run")
    try:
        spec=inventory()
    except MISS+(sp.SubprocessError,) as err:
        note("cache unavailable ("+type(err).__name__+"), using the clean lane")
        return 0 if mode=="plan" else gates("cold")
    if mode=="plan":
        with open(os.environ["GITHUB_OUTPUT"],"a") as out:
            print("key="+spec["key"],file=out)
            print("family="+spec["family"],file=out)
        note(spec["key"]+" for "+os.environ["EXPECT"])
        return 0
    if not spec["key"]==os.environ["CACHE_KEY"]:
        note("inputs changed, clean import only")
        return gates("cold")
    return run_lane(spec,Path(os.environ["RUNNER_TEMP"])/"winter-import",os.environ.get("CACHE_MATCHED_KEY"))


if __name__=="__main__":
    sys.exit(main())
