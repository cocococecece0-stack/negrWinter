"""Exercise the real title, atlas, Field and return in fresh, disposable homes."""
import argparse
import json
import os
from pathlib import Path
import platform
import signal
import subprocess as sp
import tempfile
import time

import gate

TEST = "tools/release/wave9_slot7_entry.gd"
GODOT = os.getenv("GODOT", "godot")


def cut_on_request(cmd, home, env, log):
    """Only kill our child after it wrote a genuine Atlas request. Never edit the marker."""
    start = time.monotonic()
    with log.open("wb") as fd, sp.Popen(cmd, env=env, stdout=fd, stderr=sp.STDOUT) as proc:
        try:
            while proc.poll() is None and time.monotonic()-start < 150:
                for file in Path(home).rglob("startup-v1.[01]"):
                    if b'"stage":"field_request"' in file.read_bytes():
                        proc.kill()
                        code = proc.wait(timeout=15)
                        if code != -signal.SIGKILL or gate.ERROR.search(log.read_text(errors="replace")):
                            raise RuntimeError("invalid interruption")
                        return {"name": "interruption", "status": "intentional", "exit": code,
                                "marker": "field_request", "seconds": round(time.monotonic()-start, 3)}
                time.sleep(.04)
            raise RuntimeError("did not reach field_request")
        finally:
            if proc.poll() is None:
                proc.kill()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--interrupt", action="store_true")
    parser.add_argument("--draw", action="store_true", help="real window and viewport, no fixed timestep")
    parser.add_argument("--compare", action="store_true", help="same entry path on uninstrumented checkout")
    parser.add_argument("--renderer", default="mobile", choices=("mobile", "forward_plus"))
    args = parser.parse_args()
    if args.interrupt and (args.draw or args.compare or os.name!="posix"):
        parser.error("--interrupt needs the instrumented headless build on POSIX")
    out=args.out.resolve()
    out.mkdir(parents=True,exist_ok=True)
    os.chdir(gate.ROOT)
    summary={"revision":sp.check_output(["git","rev-parse","HEAD"],text=True).strip(),
             "engine":gate.engine_version(GODOT),"platform":platform.platform(),"runs":[]}
    with tempfile.TemporaryDirectory(prefix="campaign-wave9-slot7-") as home:
        env=gate.isolated(home)
        runs=[("new",30,[]),("continue",60,["--resume"])]
        if not args.compare and not args.draw:
            runs[0][2].append("--settings-check")
        if args.interrupt:
            runs=[("cut",30,[]),("recovery",60,["--settings-check","--expect-gap","--resume"])]
        for name,hz,extra in runs:
            mode=["--audio-driver","Dummy"] if args.draw else ["--headless","--fixed-fps",str(hz)]
            cmd=[GODOT,*mode,"--rendering-method",args.renderer,"--script",TEST,
                 "--","--touch","--life-test","--story-test","--disposable","--title-menu","--interactive",*extra]
            cmd+=["--draw"] if args.draw else ["--fixed-step-test"]
            if not args.compare:
                cmd.append("--balance")
            log=out/(name+".log")
            if name=="cut":
                result=cut_on_request(cmd,home,env,log)
            else:
                marker="W9S7_ENTRY_PASS resume="+("true" if "--resume" in extra else "false")
                result=gate.run(cmd,log,env,600 if args.draw else 180,marker)
                content=log.read_text()
                for required in ["ENTRY field_live","ENTRY exit"]+(["W9S7_SETTINGS_PASS"] if "--settings-check" in extra else []):
                    if required not in content and result["status"]=="pass":
                        result["status"]="missing "+required
            # Capture only our bounded numeric marker, including on timeout.
            for snap in Path(home).rglob("startup-v1.[01]"):
                if not snap.is_symlink() and snap.stat().st_size<=8192:
                    (out/(name+"-"+snap.name+".json")).write_bytes(snap.read_bytes())
            summary["runs"].append(result)
            (out/"entry.json").write_text(json.dumps(summary,indent=2)+"\n")
            print(name,result["status"],result["exit"],result["seconds"],flush=True)
            if result["status"] not in ("pass","intentional"):
                raise SystemExit(1)


if __name__=="__main__":
    main()
