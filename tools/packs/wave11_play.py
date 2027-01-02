"""Use the existing title, city and save tests against the actual filtered PCK.

The external driver and temporary public key are deliberately outside res://.
Only the two test inheritance paths are relocated, without editing any fixture.
"""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile

from district_check import ROOT, server
from district_lane import VERSION
from wave11_export import sha, require


def driver(home):
    parent=ROOT/"tools/perf/wave9_slot6_route.gd"
    for script in ("tools/perf/wave9_slot6_reentry.gd","tools/packs/district_session.gd"):
        path=ROOT/script
        first,rest=path.read_text().split("\n",1)
        require(first=='extends "res://tools/perf/'+parent.name+'"',"recheck driver inheritance")
        copy=home/path.name
        copy.write_text("extends "+json.dumps(str(parent))+"\n"+rest)
        parent=copy
    return parent


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("split",type=Path,help="successful wave11_rehearse output")
    parser.add_argument("--profile",choices=["astc","bptc"],required=True)
    parser.add_argument("--logs",type=Path,required=True)
    args=parser.parse_args()
    root=args.split.resolve()
    game=root/"split.pck"
    meta=json.loads((root/"audit.json").read_text())
    require(sha(game)==meta["base_sha256"],"base changed")
    require("WAVE11_PROBE_END []" in (root/"mounted.log").read_text(),"missing mount proof")
    engine=os.getenv("GODOT","godot")
    require(subprocess.check_output([engine,"--version"],text=True).strip()==VERSION,"Godot version")
    logs=args.logs.resolve()
    require(not logs.is_relative_to(ROOT),"external logs only")
    logs.mkdir(parents=True,exist_ok=False)
    mobile=args.profile=="astc"
    flags=["--disposable","--cities","--corridors","--touch","--title-menu","--ios" if mobile else "--pc"]
    with tempfile.TemporaryDirectory(prefix="w4-fixture-w11-") as temp:
        home=Path(temp)
        session=driver(home)
        # Keep the current directory empty, including during Continue.
        cwd=home/"empty"
        cwd.mkdir()
        env=dict(os.environ,HOME=temp,XDG_DATA_HOME=str(home/"data"),XDG_CONFIG_HOME=str(home/"config"),
                 XDG_CACHE_HOME=str(home/"cache"),NW_PACK_OUT=temp)

        def run(name,*options,hz=30):
            bake=name=="bake"
            cmd=[engine,"--headless","--fixed-fps",str(hz),"--resolution","2436x1125",
                 "--rendering-method","mobile" if mobile else "forward_plus"]
            if not bake:
                cmd.extend(["--main-pack",str(game)])
            cmd.extend(["--script","tools/packs/district_bake.gd" if bake else str(session),
                        "--",*flags,*options])
            if hz==30:
                cmd.append("--30hz")
            log=logs/(name+".log")
            with log.open("w") as f:
                proc=subprocess.run(cmd,cwd=ROOT if bake else cwd,env=env,timeout=180,
                                    stdout=f,stderr=subprocess.STDOUT)
                print("exit="+str(proc.returncode),file=f)
            text=log.read_text(errors="replace")
            print(name,proc.returncode,flush=True)
            require(not proc.returncode and ("generation=2" if bake else "DISTRICT_END []") in text
                    and not any(s in text for s in ("SCRIPT ERROR","ERROR:","FAIL ","leaked at exit",
                                                   "still in use at exit")), "inspect "+str(log))

        run("bake","--fixture")
        directory=home/args.profile
        paths={}
        for index in (1,2):
            envelope=json.loads((directory/f"fixture{index}.json").read_text())
            packs=json.loads(envelope["payload"])["packs"]
            if index==1:
                require({p["id"]:p["bytes"] for p in packs}==meta["packs"],"archive sizes changed")
                require({p["id"]:p["sha256"] for p in packs}==meta["pack_sha256"],"different generation")
            paths.update({"/"+row["path"]:directory/row["path"] for row in packs})
        run("missing","--missing")
        with server(home,env,paths) as http:
            run("launcher","--launcher")
            require(len(set(http.gets))==6,"initial closure")
        run("new","--regions")
        run("continue","--continue",hz=60)
        with server(home,env,paths) as http:
            run("update","--install","--update")
            require(len(http.gets)==1 and http.gets[0].startswith("/packs/corridors/"),"unexpected fetch")
        run("latest","--continue","--latest",hz=60)
    print("WAVE11_PLAY_PASS",args.profile)


if __name__=="__main__":
    main()
