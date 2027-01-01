#!/usr/bin/env python3
"""Inclusive main-thread scopes in a disposable copy. Never run the editor here."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3]
WATCH = {
    "country/coast_traffic": "_ready advance",
    "country/touring": "setup drive _advance _pose select_model",
    "coupe": "step configure",
    "transport/service": "_physics_process _dispatch build",
    "transport/garage/coach": "build _process set_far sync",
    "transport/garage/street": "mesh",
    "transport/boulevard": "_ready advance",
    "transport/vehicle_registry/walkers": "_on_add _on_remove scan",
    "living/residents": "_physics_process",
    "living/shoulder": "_physics_process",
    "living_v4/director": "_physics_process context ui_snapshot memories",
    "life/actions": "_physics_process",
    "life/citizens": "tick",
    "life/encounters": "tick",
    "aurelia_walker": "setup _process _apply",
    "flight/expedition": "physics _ledge height",
}
SCOPE = """extends RefCounted
static var costs := {}
var line: Array
var start: int

func _init(key: String):
	if not costs.has(key): costs[key] = [0,0,0,0]
	line = costs[key]
	start = Time.get_ticks_usec()

func _notification(what):
	if what != NOTIFICATION_PREDELETE or line.is_empty(): return
	var spent := Time.get_ticks_usec()-start
	line[0] += 1
	line[1] += spent
	if spent > line[2]:
		line[2] = spent
		line[3] = Engine.get_physics_frames()

static func dump():
	print("INCLUSIVE_US ",JSON.stringify(costs))
	costs.clear()
"""


def stage(target, case):
    for item in ("native", "tools"):
        shutil.copytree(ROOT / item, target / item, symlinks=True)
    for item in (".godot", "assets", "project.godot", "data", "scripts", "platform"):
        (target / item).symlink_to(ROOT / item)
    scope = "tools/qa/wave9_slot3/wave9_slot3_clock.gd"
    (target / scope).write_text(SCOPE)
    hook = f'preload("res://{scope}")'
    for module, names in WATCH.items():
        file = target / ("native/" + module + ".gd")
        script = file.read_text()
        for name in names.split():
            pattern = rf"^((?:static )?func {name}\([^\n]*\)[^\n]*:\s*?\n)(?=\t)"
            code = f'\tvar _timing = {hook}.new("{module}.{name}")\n'
            script, n = re.subn(pattern, lambda m: m[1] + code, script, flags=re.M)
            if n != 1:
                raise RuntimeError(f"expected one scope in {module}.{name}, got {n}")
        file.write_text(script)
    source = target / f"tools/qa/wave9_slot3/wave9_slot3_{case}.gd"
    marker = "\tframes.clear()" if case == "entry" else "\tassert(pool.size()"
    content = source.read_text()
    if content.count(marker) != 1:
        raise RuntimeError("probe missing")
    source.write_text(content.replace(marker, f"\t{hook}.dump()\n"+marker))
    return source.relative_to(target)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("case", choices=["entry", "road"])
    ap.add_argument("--hz", type=int, default=30, choices=[30, 60])
    args = ap.parse_args()
    with tempfile.TemporaryDirectory(prefix="w4-fixture-wave9-") as tmp:
        target = Path(tmp) / "project"
        script = stage(target, args.case)
        env = dict(os.environ, XDG_DATA_HOME=tmp, XDG_CONFIG_HOME=tmp)
        cmd = [os.environ.get("GODOT", "godot"), "--headless", "--rendering-method", "mobile",
               "--fixed-fps", str(args.hz), "--script", str(script), "--", "--touch", "--disposable"]
        if args.hz == 30:
            cmd.append("--30")
        if args.case == "entry":
            cmd += ["--title-menu", "--life-test"]
        result = subprocess.run(cmd, cwd=target, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, timeout=320)
        print(result.stdout, end="")
        marker = "WAVE9_SLOT3_ENTRY_PASS" if args.case == "entry" else "M1_STOP_PASS"
        if (result.returncode or marker not in result.stdout or "INCLUSIVE_US " not in result.stdout
                or re.search(r"ERROR:|Assertion failed|still in use|instances leaked", result.stdout)):
            raise SystemExit(1)


if __name__ == "__main__":
    main()
