"""Inclusive simulation timings. Insert RAII timers in an ephemeral copy only."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
SCOPE = """extends RefCounted
static var samples := {}
var row: Array
var stamp: int

func _init(key:String):
	if not samples.has(key): samples[key]=[]
	row=samples[key]
	stamp=Time.get_ticks_usec()

func _notification(what):
	if what==NOTIFICATION_PREDELETE:
		row.push_back(Time.get_ticks_usec()-stamp)

static func dump():
	for key in samples:
		var row:Array=samples[key]
		row.sort()
		var n:=row.size()
		if n==0: continue
		print("W11_COST_US ",key," ",JSON.stringify({"n":n,"p50":row[n/2],"p95":row[ceili(.95*n)-1],"p99":row[ceili(.99*n)-1],"max":row[n-1]}))
"""

def trial(root, case, hz, target):
    road = case == "drive"
    for folder in ["native", "tools"]:
        shutil.copytree(root / folder, target / folder, symlinks=True)
    for folder in [".godot", "project.godot", "platform", "assets", "data", "scripts"]:
        (target / folder).symlink_to(root / folder)
    qa = target / "tools/qa/wave11_sandbox"
    qa.mkdir(exist_ok=True)
    for source in HERE.glob("wave11_*entry.gd"):
        shutil.copy2(source, qa / source.name)
    (qa / "wave11_timer.gd").write_text(SCOPE)
    clock = 'preload("res://tools/qa/wave11_sandbox/wave11_timer.gd")'
    names = ({"country/coast_traffic": "advance", "country/touring": "drive _pose",
              "transport/handling": "integrate"} if road else
             {"living/residents": "_physics_process", "living/people_v4/patrons": "update",
              "life/citizens": "tick", "aurelia_visit": "step", "aurelia_flow": "advance",
              "transport/service": "_physics_process"})
    for module, funcs in names.items():
        path = target / f"native/{module}.gd"
        code = path.read_text()
        for func in funcs.split():
            match = rf"^(func {func}\([^\n]*\)[^\n]*:\s*?\n)(?=\t)"
            hook = f'\tvar _scope11 = {clock}.new("{module}.{func}")\n'
            code, n = re.subn(match, lambda m: m[1] + hook, code, flags=re.M)
            if n != 1:
                raise ValueError((module, func, n))
        path.write_text(code)
    script = target / "tools/m1/drive.gd" if road else qa / "wave11_stroll_entry.gd"
    marker = '\tprint("M1_DRIVE_PASS ' if road else '\tprint("W11_STROLL '
    body = script.read_text()
    if body.count(marker) != 1:
        raise ValueError(marker)
    script.write_text(body.replace(marker, f"\t{clock}.dump()\n" + marker))
    args = [os.environ.get("GODOT", "godot"), "--headless", "--rendering-method", "mobile",
            "--audio-driver", "Dummy", "--fixed-fps", str(hz), "--script", str(script.relative_to(target)),
            "--", "--touch", "--disposable", "--hz=" + str(hz)]
    if hz == 30:
        args += ["--30", "--hz30"]
    if not road:
        args += ["--title-menu", "--life-test", "--short"]
    home = str(target.parent)
    env = dict(os.environ, HOME=home, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home)
    head = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip()
    print("W11_PROFILE", case, head, *args, flush=True)
    result = subprocess.run(args, cwd=target, env=env, timeout=280, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="")
    expected = "M1_DRIVE_PASS" if road else "W11_STROLL_PASS"
    if result.returncode or expected not in result.stdout or "SCRIPT ERROR" in result.stdout:
        raise SystemExit(1)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("case", choices=["drive", "streets"])
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--hz", type=int, choices=[30, 60], default=30)
    opts = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="w4-fixture-campaign-qa-campaign-rv6-campaign-rv4-") as tmp:
        trial(opts.root.resolve(), opts.case, opts.hz, Path(tmp) / "project")
