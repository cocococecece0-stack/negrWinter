"""Build a local data-only split and open that PCK, with no device export."""
import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from district_lane import ROOT, VERSION
from package import require


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source",type=Path,help="exact monolithic --export-pack output")
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--profile",choices=["astc","bptc"],required=True)
    args=parser.parse_args()
    out=args.out.resolve()
    require(not out.is_relative_to(ROOT) and not out.exists(), "new external output only")
    out.mkdir(parents=True)
    editor=os.environ.get("GODOT","godot")
    require(subprocess.check_output([editor,"--version"],text=True).strip()==VERSION, "Godot version")
    base=out/"split.pck"
    flags=["--disposable","--cities","--corridors","--ios" if args.profile=="astc" else "--pc"]
    with tempfile.TemporaryDirectory(prefix="w11-pck-") as temp:
        def run(label,cmd,markers):
            home=Path(temp)/label
            home.mkdir()
            env=dict(os.environ,NW_PACK_OUT=temp,HOME=str(home),XDG_DATA_HOME=str(home/"data"),
                     XDG_CONFIG_HOME=str(home/"config"),XDG_CACHE_HOME=str(home/"cache"))
            log=out/(label+".log")
            with log.open("w") as f:
                # An editor can resolve a missing pack entry on the host filesystem.
                # Open the pack from an empty directory without a source checkout.
                cwd=home if "--main-pack" in cmd else ROOT
                result=subprocess.run(cmd,cwd=cwd,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=240)
                print("exit="+str(result.returncode),file=f)
            text=log.read_text(errors="replace")
            print(label,result.returncode,flush=True)
            require(result.returncode==0 and all(m in text for m in markers)
                    and not any(err in text for err in ("ERROR:","SCRIPT ERROR","FAIL ","leaked at exit",
                                                         "still in use at exit")), "inspect "+str(log))

        run("fixture",[editor,"--headless","--script","tools/packs/district_bake.gd","--",
                       *flags,"--fixture"],["DISTRICT_BAKE","generation=2"])
        run("integrity",[editor,"--headless","--script","tools/packs/district_integrity.gd","--",*flags],
            ["DISTRICT_INTEGRITY","failed=0"])
        run("filter",[sys.executable,"-B","tools/packs/wave11_export.py",str(args.source.resolve()),
                      "--profile",args.profile,"--bake",temp,"--base",str(base),"--report",str(out/"audit.json")],
            ["WAVE11_PCK_PASS"])
        for stage,mode,markers in [("title",["--offline"],[]),("mounted",[],["WAVE11_MOUNTED remaps=34 packs=6"])]:
            run(stage,[editor,"--headless","--main-pack",str(base),"--fixed-fps","30",
                       "--rendering-method","mobile" if args.profile=="astc" else "forward_plus",
                       "--resolution","2436x1125","--script",str(ROOT/"tools/packs/wave11_probe.gd"),
                       "--",*flags,"--title-menu","--touch","--"+args.profile,*mode],
                ["WAVE11_PROBE_END []",*markers])
    print("WAVE11_REHEARSAL_PASS",args.profile)


if __name__=="__main__":
    main()
