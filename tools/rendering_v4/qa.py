"""Launch serial isolated render checks. No media capture or GPU timing estimates."""
import argparse
import csv
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

def run(a):
    dest=Path(a.out)
    dest.mkdir(exist_ok=True,parents=True)
    assert subprocess.check_output(["godot","--version"],text=True).startswith("4.7.2.stable")
    for case in a.points.split(":"):
        for mode in a.mode.split(","):
            for omit in a.omit.split(","):
                name=f"{case}-{a.backend}-{mode}-{omit}-{a.debug}"
                print(name,flush=True)
                flags=["--headless"] if a.backend=="headless" else ["--disable-render-loop","--disable-vsync","--resolution",a.size]
                method="mobile" if a.backend=="headless" else a.backend
                cmd=["godot",*flags,"--audio-driver","Dummy","--rendering-method",method,"--fixed-fps","30","--script","tools/rendering_v4/route.gd","--","--pc" if method=="forward_plus" else "--touch","--variant="+mode,"--point="+case,"--states="+a.states,"--samples="+str(a.samples),"--debug="+a.debug,"--omit="+omit,"--inventory"]
                if a.capture:
                    frames = (dest / name).resolve()
                    frames.mkdir(exist_ok=True)
                    cmd.append("--capture="+str(frames))
                if a.hour is not None: cmd.append("--hour="+str(a.hour))
                cmd.append("--stride="+str(a.stride))
                if not a.simple: cmd.append("--layers")
                if a.backend!="headless": cmd=["xvfb-run","-a",*cmd]
                log=dest/(name+".log")
                log.with_suffix(".csv").unlink(missing_ok=True)
                with tempfile.TemporaryDirectory(prefix="rv4-") as home, log.open("w") as f:
                    env=dict(os.environ,XDG_DATA_HOME=home,XDG_CONFIG_HOME=home,MALLOC_ARENA_MAX="2")
                    rc=subprocess.call(["timeout","-k","10","355",*cmd],env=env,stdout=f,stderr=subprocess.STDOUT)
                data=log.read_text()
                rows=[json.loads(s[4:]) for s in data.splitlines() if s.startswith("RV4 ")]
                if rc or "ROUTE_OK" not in data or not rows or re.search(r"ERROR:|Assertion failed|leaked at exit|still in use",data):
                    print(data[-1250:])
                    raise RuntimeError(f"exit={rc}, inspect {log}")
                with (dest/(name+".csv")).open("w",newline="") as f:
                    w=csv.DictWriter(f,fieldnames=list(rows[0]),lineterminator="\n")
                    w.writeheader()
                    w.writerows(rows)
                print("OK",len(rows),rows[-1]['draws'],rows[-1]['prim'],flush=True)

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--points",default="north:exchange:canal:arches:ride:gate")
    p.add_argument("--mode",choices=["base","v4","base,v4"],default="base,v4")
    p.add_argument("--stride",type=int,default=1)
    p.add_argument("--capture",action="store_true")
    p.add_argument("--hour",type=float)
    p.add_argument("--backend",choices=["headless","mobile","forward_plus","gl_compatibility"],default="mobile")
    p.add_argument("--states",default="clear,rain,storm")
    p.add_argument("--samples",type=int,default=3)
    p.add_argument("--size",default="480x270")
    p.add_argument("--simple",action="store_true",help="Skip frozen-pose comparisons after the last sample")
    p.add_argument("--omit",default="")
    p.add_argument("--debug",default="")
    p.add_argument("--out",default="build/rendering_v4")
    run(p.parse_args())
