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
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    editor = os.environ.get("GODOT","godot")
    version = gate.engine_version(editor)
    cache.need(version == cache.VERSION, "unexpected engine")
    root = cache.ROOT
    files = subprocess.check_output(["git","ls-files","-z"],cwd=root,text=True).strip("\0").split("\0")
    start = time.monotonic()
    spec = cache.plan(root,files,["local-rehearsal",platform.platform(),version])
    print("plan_s",round(time.monotonic()-start,3),"receipts",len(spec["rows"]),flush=True)
    with tempfile.TemporaryDirectory(prefix="full-import-") as scratch:
        tmp = Path(scratch)
        game = tmp/"game"
        for name in files:
            (game/name).parent.mkdir(exist_ok=True,parents=True)
            shutil.copyfile(root/name,game/name)
        with tempfile.TemporaryDirectory(dir=tmp) as staging:
            quarantine = Path(staging)/"cache"
            start = time.monotonic()
            size = cache.stage(root,quarantine,spec)
            staged = time.monotonic()
            restored = cache.restore(game,quarantine,spec)
            cache.need(restored == size,"incomplete restore")
            print("stage_s",round(staged-start,3),"restore_s",round(time.monotonic()-staged,3),
                  "bytes",restored,flush=True)
        imported = game/".godot"/"imported"
        previous = {p.name:p.stat().st_mtime_ns for p in imported.iterdir() if p.suffix!=".md5"}
        result = gate.run([editor,"--headless","--path",str(game),"--import"],
                          args.out/"warm.log",gate.isolated(str(tmp/"home")),7200,"[ DONE ] loading_editor_layout")
        cache.need(result["status"]=="pass",str(result))
        rebuilt = [p for p,stamp in previous.items() if not (imported/p).exists()
                   or (imported/p).stat().st_mtime_ns!=stamp]
        drift = [p for p in files if p.endswith(".import") and (root/p).read_bytes()!=(game/p).read_bytes()]
        report = {"version":version,"warm_s":result["seconds"],"restored":len(previous),
                  "rebuilt":rebuilt,"sidecar_changes":drift,"bytes":restored}
        (args.out/"replay.json").write_text(json.dumps(report,indent=2))
        print("warm_s",result["seconds"],"restored",len(previous),"rebuilt",len(rebuilt),"sidecars",len(drift))
        cache.manifest(imported,spec,False)
        cache.need(not rebuilt,"editor regenerated cached assets")
        print("FULL_IMPORT_REPLAY_PASS")


if __name__ == "__main__":
    main()
