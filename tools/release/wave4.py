"""Focused integration routes on an imported checkout. No builds, exports or persistent slots."""
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
CASES = [
    ("tools/wave4/ledger", "PASS causal graph", []),
    ("tools/wave4/storage", "PASS additive", []),
    ("tools/animation_v2/actions", "ACTIONS_PASS", []),
    ("native/interface/qa/wave4/route", "WAVE4_ROUTE_PASS", ["--interactive"]),
    ("native/interface/qa/wave4/night_navigation", "NIGHT_NAV_PASS", ["--interactive"]),
    ("tools/living_v4/scene", "LIVING_SCENE checks=23 failures=[]", ["--life-test"]),
    ("tools/living_v4/relays", "LIVING_RELAYS checks=33 failures=[]", []),
    ("tools/build_audit/presentation", "PASS presentation", ["--cine-test", "--release-qa"]),
]
for rate in (30, 60):
    for route, marker, args in [
        ("tools/wave4/echo_phone", "GHOST_PASS hz=" + str(rate), ["--life-test"]),
        ("tools/wave4/play", "COVERAGE 31/31 missing []", ["--all"]),
        ("tools/unified/forge", "FORGE_PASS " + str(rate) + "Hz", []),
    ]:
        CASES.append((route, marker, args + (["--hz30"] if rate == 30 else [])))


def main():
    sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    print("HEAD", sha, flush=True)
    for path, marker, args in CASES:
        rate = "30" if "--hz30" in args else "60"
        with tempfile.TemporaryDirectory(prefix="w4-fixture-campaign-") as tmp:
            env = dict(os.environ, XDG_DATA_HOME=tmp, XDG_CONFIG_HOME=tmp, W4_SHA=sha)
            for key in ("OUT", "NW_FRAMES", "NW_LIVING_MEDIA"):
                env.pop(key, None)
            cmd = ["godot", "--headless", "--fixed-fps", rate, "--resolution", "2436x1125",
                   "--script", path + ".gd", "--", "--touch", "--disposable", *args]
            result = subprocess.run(cmd, cwd=ROOT, env=env, timeout=180, text=True,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            print(path, rate, result.stdout, flush=True)
            if result.returncode or marker not in result.stdout or re.search(
                    r"ERROR:|Assertion failed|FAIL|instances were leaked|still in use", result.stdout):
                raise SystemExit("Failed " + path)
    print("PASS", len(CASES), "Wave 4 checks")


if __name__ == "__main__":
    main()
