"""Independent UI/road checks. Use existing drivers and assertions without capture/export."""
import argparse
import json
import os
from pathlib import Path
import platform
import re
import subprocess as sp
import tempfile

import gate

GODOT=os.environ.get("GODOT","godot")


def cases():
    for name,path,marker in (
        ("journey","tools/interface/journey","JOURNEY_PASS"),
        ("settings","native/interface/qa/wave4/reference_settings","REFERENCE_SETTINGS_PASS"),
        ("route","native/interface/qa/wave4/route","WAVE4_ROUTE_PASS"),
        ("night","native/interface/qa/wave4/night_navigation","NIGHT_NAV_PASS"),
        ("controls","tools/interface/phone_ui_regression","PHONE_UI_PASS"),
        ("m1-lens","tools/m1/qualify","M1_LENS_PASS")):
        yield name,path,60,marker,["--interactive"]
    for size in ["960x444","2436x1125"]:
        yield "handset-"+size,"tools/interface/physical_phone_regression",60,"PHYSICAL_PHONE_UI_PASS",[
            "--physical-phone-qa","--window="+size,"--interactive"]
    for name,mode in (("layout","--layout-only"),("atlas-drive","--atlas-drive")):
        marker="DRIVE_LAYOUT_RESULT" if name=="layout" else "DRIVE_ATLAS_RESULT"
        yield name,"tools/driving_hud/reference",60,marker,["--interactive","--driving-after",mode]
    for hz in (30,60):
        yield f"flight-{hz}","tools/flight/touch",hz,"PILOT_PASS",["--district=0",f"--hz={hz}"]
        yield f"cassette-{hz}","tools/wave8/flight_context",hz,"PILOT_PASS",["--district=0",f"--hz={hz}"]
        yield f"echo-{hz}","tools/wave4/echo_phone",hz,f"GHOST_PASS hz={hz} opens=1 additional_grants=0",[
            "--life-test",*(["--hz30"] if hz==30 else [])]
        for who in ("drive","stop"):
            yield f"m1-{who}-{hz}","tools/m1/"+who,hz,"M1_"+who.upper()+"_PASS",(["--30"] if hz==30 else [])


def main():
    cli=argparse.ArgumentParser()
    cli.add_argument("--out",required=True,type=Path)
    cli.add_argument("--only",default=".")
    args=cli.parse_args()
    dest=args.out.resolve()
    dest.mkdir(parents=True,exist_ok=True)
    os.chdir(gate.ROOT)
    report={"platform":platform.platform(),"godot":gate.engine_version(GODOT),
            "sha":sp.check_output(["git","rev-parse","HEAD"],text=True).strip(),"cases":[]}
    for name,path,hz,expected,flags in cases():
        if not re.search(args.only,name):
            continue
        with tempfile.TemporaryDirectory(prefix="w4-fixture-campaign-qa-slot7-") as profile:
            command=[GODOT,"--headless","--rendering-method","mobile","--fixed-fps",str(hz),
                     "--resolution",name[8:] if name.startswith("handset-") else "2436x1125",
                     "--script",path+".gd","--","--touch","--disposable","--fixed-step-test",*flags]
            log=dest/(name+".log")
            result=gate.run(command,log,gate.isolated(profile),420,expected)
            if name in ("layout","atlas-drive") and result["status"]=="pass" and "failures=[]" not in log.read_text():
                result["status"]="layout failure"
            print(name,result["status"],result["exit"],result["seconds"],flush=True)
            report["cases"].append(result)
            (dest/"routes.json").write_text(json.dumps(report,indent=2)+"\n")
    if not report["cases"] or any(c["status"]!="pass" for c in report["cases"]):
        raise SystemExit(1)


if __name__=="__main__":
    main()
