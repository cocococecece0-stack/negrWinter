"""No exports. Exercise clean and cached Godot imports in disposable projects."""
import argparse
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import time

import gate
import iphone_cache as cache

EDITOR=os.getenv("GODOT","godot")
ENGINE=[platform.system(),platform.machine(),cache.VERSION,(cache.ROOT/cache.PIN).read_text()]
REAL=["assets/country/forest_ground_04_Diffuse.jpg","assets/country/forest_ground_04_arm.jpg",
      "assets/country/forest_ground_04_nor_gl.jpg","assets/transport/motor.ogg",
      "assets/morozov/facades/parts/mobile_far_parapet.obj","native/eclipse.svg"]


def rejects(label, func):
    try:
        func()
    except (OSError,ValueError):
        return
    raise RuntimeError("accepted "+label)


def imported(project, label, out):
    with tempfile.TemporaryDirectory(prefix="slot7-import-") as d:
        cmd=[EDITOR,"--headless","--path",str(project),"--import"]
        result=gate.run(cmd,out/(label+".log"),gate.isolated(d),360,"[ DONE ] loading_editor_layout")
    cache.need(result["status"]=="pass",str(result))
    return result["seconds"]


def scenario(out,real):
    name="sample" if real else "tiny"
    with tempfile.TemporaryDirectory(prefix="slot7-cache-") as d:
        root=Path(d)
        source=root/"inputs"
        source.mkdir()
        (source/"project.godot").write_text('config_version=5\n[application]\nconfig/name="CacheQA"\n'
            '[rendering]\ntextures/vram_compression/import_etc2_astc=true\n')
        (source/"demo.gd").write_text("extends Node\n")
        if real:
            for asset in REAL:
                (source/asset).parent.mkdir(parents=True,exist_ok=True)
                for path in (asset,asset+".import"):
                    shutil.copyfile(cache.ROOT/path,source/path)
        else:
            for color in ["gold","blue"]:
                (source/(color+".svg")).write_text(
                    '<svg width="48" height="48" xmlns="http://www.w3.org/2000/svg">'
                    f'<circle cx="24" cy="24" r="19" fill="{color}"/></svg>\n')
            bootstrap=shutil.copytree(source,root/"bootstrap")
            imported(bootstrap,"bootstrap",out)
            for p in bootstrap.glob("*.import"):
                shutil.copyfile(p,source/p.name)
        def key(where,extra=None):
            return cache.plan(where,[p.relative_to(where).as_posix() for p in where.rglob("*")
                                     if p.is_file() and ".godot" not in p.parts],extra or ENGINE)
        cold=shutil.copytree(source,root/"cold")
        plan=key(cold)
        t=imported(cold,name+"-cold",out)
        vault=root/"vault"
        size=cache.stage(cold,vault,plan)
        warm=shutil.copytree(source,root/"warm")
        (warm/"demo.gd").write_text("extends Node\n# gameplay change\n")
        cache.need(plan==key(warm),"code-only edit invalidated assets")
        start=time.monotonic()
        cache.restore(warm,vault,plan)
        verify=time.monotonic()-start
        def stamps():
            return {p.name:p.stat().st_mtime_ns for p in (warm/".godot/imported").iterdir()}
        before=stamps()
        w=imported(warm,name+"-warm",out)
        after=stamps()
        retained=sum(before[p]==after.get(p) for p in before if not p.endswith(".md5"))
        total=sum(not p.endswith(".md5") for p in before)
        cache.need(cache.manifest(warm/".godot/imported",plan,True)==json.loads((vault/cache.INDEX).read_text()),
                   "warm product mismatch")
        cache.need(retained==total,"Godot rebuilt cached outputs")
        print(name,"cold_s",t,"warm_s",w,"verify_copy_s",round(verify,3),"bytes",size,
              "retained",retained,"/",total,flush=True)
        dst=root/"reject"
        dst.mkdir()
        def bad(why,spec=plan):
            rejects(why,lambda:cache.restore(dst,vault,spec))
            cache.need(not (dst/".godot").exists(),"partial publication")
        rejects("missing",lambda:cache.restore(dst,root/"absent",plan))
        rejects("oversize",lambda:cache.stage(cold,root/"small",plan,1024 if real else 1))
        file=next(p for p in (vault/"imported").iterdir() if not p.name.endswith(".md5"))
        file.rename(root/"saved")
        bad("missing file")
        file.write_bytes(b"bad receipt")
        bad("corruption")
        file.unlink()
        file.symlink_to(root/"saved")
        bad("symlink")
        file.unlink()
        (root/"saved").rename(file)
        index=vault/cache.INDEX
        raw=index.read_bytes()
        table=json.loads(raw)
        table["mappings"][next(iter(plan["rows"]))][0]="uid://unrelated"
        index.write_text(json.dumps(table))
        bad("replaced UID")
        index.write_bytes(raw)
        bad("platform",key(source,ENGINE+["other"]))
        p=source/"project.godot"
        original=p.read_text()
        p.write_text(original.replace("true","false"))
        bad("config",key(source))
        p.write_text(original)
        first=next(source.rglob("*.import"))
        original=first.read_text()
        first.write_text(original.replace('source_file="res://','source_file="res://wrong'))
        rejects("mapping",lambda:key(source))
        first.write_text(original+"\n")
        bad("sidecar",key(source))
        first.write_text(original)
        asset=first.with_suffix("")
        with asset.open("ab") as stream:
            stream.write(b"\n")
        bad("changed",key(source))
        asset.unlink()
        rejects("orphan import",lambda:key(source))
        first.unlink()
        bad("deleted",key(source))
        # Exercise an actual fresh editor import after validation rejected a stale cache.
        fallback=shutil.copytree(source,root/"fallback")
        fallback_plan=key(fallback)
        seconds=imported(fallback,name+"-fallback",out)
        cache.manifest(fallback/".godot/imported",fallback_plan,True)
        print(name,"fallback_s",seconds,"no stale derivative",flush=True)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--inventory",action="store_true")
    args=parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    cache.need(gate.engine_version(EDITOR)==cache.VERSION,"wrong toolchain")
    scenario(args.out,False)
    scenario(args.out,True)
    if args.inventory:
        paths=subprocess.check_output(["git","ls-files","-z"],cwd=cache.ROOT,text=True).split("\0")[:-1]
        plan=cache.plan(cache.ROOT,paths,ENGINE)
        m=cache.manifest(cache.ROOT/".godot/imported",plan,False)
        print("actual imports",len(plan["rows"]),"verified bytes",m["bytes"],plan["key"])
    print("W9S7_CACHE_PASS")


if __name__=="__main__":
    main()
