"""Replay a full verified import in an isolated checkout. No templates or exports."""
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


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--partial", action="store_true",
                        help="replace one real normal inside the disposable copy only")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    editor = os.environ.get("GODOT","godot")
    version = gate.engine_version(editor)
    cache.need(version == cache.VERSION, "unexpected engine")
    root = cache.ROOT
    files = subprocess.check_output(["git","ls-files","-z"],cwd=root,text=True).strip("\0").split("\0")
    start = time.monotonic()
    toolchain = ["local-rehearsal",platform.platform(),version]
    spec = cache.plan(root,files,toolchain)
    mode = "partial" if args.partial else "exact"
    print("plan_s",round(time.monotonic()-start,3),"receipts",len(spec["rows"]),flush=True)
    with tempfile.TemporaryDirectory(prefix="full-import-") as scratch:
        tmp = Path(scratch)
        game = tmp/"game"
        for name in files:
            (game/name).parent.mkdir(exist_ok=True,parents=True)
            shutil.copyfile(root/name,game/name)
        current = spec
        changed = []
        if args.partial:
            folder = game/"assets/detail"
            shutil.copyfile(folder/"white_sandstone_bricks_nor_gl_2k.jpg",
                            folder/"cobblestone_floor_03_nor_gl_2k.jpg")
            current = cache.plan(game,files,toolchain)
            changed = [r for r,v in current["leaves"].items() if v != spec["leaves"].get(r)]
            cache.need(current["family"]==spec["family"] and
                       {r.split(".jpg-")[0] for r in changed}==
                       {"cobblestone_floor_03_nor_gl_2k","cobblestone_floor_03_arm_2k"},
                       "expected only the edited image and dependent ARM")
        with tempfile.TemporaryDirectory(dir=tmp) as staging:
            quarantine = Path(staging)/"cache"
            start = time.monotonic()
            size = cache.stage(root,quarantine,spec)
            staged = time.monotonic()
            verified = {}
            restored = cache.restore(game,quarantine,current,spec["key"],verified=verified)
            if args.partial:
                eligible = set(spec["leaves"])-set(changed)
                cache.need({k for k in verified if k.endswith(".md5")}==eligible,"wrong subset")
            else:
                cache.need(restored == size,"incomplete restore")
            print("stage_s",round(staged-start,3),"restore_s",round(time.monotonic()-staged,3),
                  "bytes",restored,flush=True)
        imported = game/".godot"/"imported"
        previous = {p.name:p.stat().st_mtime_ns for p in imported.iterdir() if p.suffix!=".md5"}
        result = gate.run([editor,"--headless","--path",str(game),"--import"],
                          args.out/(mode+".log"),gate.isolated(str(tmp/"home")),7200,"[ DONE ] loading_editor_layout")
        cache.need(result["status"]=="pass",str(result))
        rebuilt = [p for p,stamp in previous.items() if not (imported/p).exists()
                   or (imported/p).stat().st_mtime_ns!=stamp]
        drift = [p for p in files if p.endswith(".import") and (root/p).read_bytes()!=(game/p).read_bytes()]
        report = {"version":version,"mode":mode,"changed":changed,
                  "sha":subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip(),
                  "warm_s":result["seconds"],"restored":len(previous),
                  "rebuilt":rebuilt,"sidecar_changes":drift,"bytes":restored}
        for name in drift:
            before = (root/name).read_text().splitlines()
            after = (game/name).read_text().splitlines()
            report.setdefault("drift_fields",{})[name]=sorted({s.split("=",1)[0] for s in set(before)^set(after)})
        unexpected=cache.unexpected_drift(cache.sidecars(root),cache.sidecars(game))
        report["unexpected"]=unexpected
        (args.out/("partial.json" if args.partial else "replay.json")).write_text(json.dumps(report,indent=2))
        print("warm_s",result["seconds"],"restored",len(previous),"rebuilt",len(rebuilt),"sidecars",len(drift))
        index = cache.manifest(imported,current,False)
        cache.need(all(index["files"].get(k)==v for k,v in verified.items()),"editor modified verified bytes")
        cache.need(not unexpected,"unexpected sidecar drift "+str(unexpected[:4]))
        cache.need(not rebuilt,"editor regenerated cached assets")
        print("FULL_IMPORT_REPLAY_PASS")


if __name__ == "__main__":
    main()
