"""Offline, isolated runs on an imported Godot checkout, with no export."""
import argparse
import os
from pathlib import Path
import re
import subprocess as sp
import tempfile
import time

SOURCE = Path(__file__).resolve().parents[3]
PREFIX = "tools/wave7/connected/"
WRITERS = {
    "PR92": "d41a5850714825d03b82502f1ef1884379f2a01f",
    "PR99": "587f600568607740597d1d82ce37dadb12378cb4",
}
BAD = re.compile(r"ERROR:|leaked at exit|still in use|\bFAIL\b|Assertion failed", re.I)
GODOT = os.environ.get("GODOT", "godot")
GROUPS = ["legacy", "wardrobe", "garage", "seams", "contacts", "loops", "cabin", "phone", "matrix"]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--project", type=Path, default=SOURCE)
parser.add_argument("--logs", type=Path, default=SOURCE / "build/qa/connected")
parser.add_argument("groups", nargs="*", help=", ".join(GROUPS + ["gpu"]))
args = parser.parse_args()
root = args.project.resolve()
args.logs.mkdir(exist_ok=True, parents=True)
sha = sp.check_output(["git", "rev-parse", "HEAD"], cwd=SOURCE, text=True).strip()


def isolated(where):
    env = os.environ.copy()
    for name in ["HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME",
                 "XDG_CACHE_HOME", "BOOT_FIXTURE"]:
        env[name] = str(where)
    return dict(env, W4_SHA=sha, MALLOC_ARENA_MAX="2", GALLIVM_PERF="nopt")


def execute(name, cmd, home, marker, timeout=360):
    log = args.logs / (name + ".log")
    print(name, flush=True)
    deadline = time.monotonic() + timeout
    # A failed GDScript assert can leave the SceneTree running indefinitely.
    # Read the log on disk, and stop only this test child if that happens.
    with tempfile.TemporaryFile() as capture:
        with sp.Popen(cmd, cwd=root, env=isolated(home), stdout=capture,
                      stderr=sp.STDOUT) as proc:
            while proc.poll() is None:
                size = os.fstat(capture.fileno()).st_size
                tail = os.pread(capture.fileno(), 8192, max(0, size - 8192))
                if time.monotonic() > deadline or b"Assertion failed" in tail or b"SCRIPT ERROR:" in tail:
                    proc.terminate()
                    try:
                        proc.wait(timeout=6)
                    except sp.TimeoutExpired:
                        proc.kill()
                    break
                time.sleep(.25)
        capture.seek(0)
        output = capture.read().decode(errors="replace")
        code = proc.returncode
    output = output.replace(str(home), "<test>").replace(str(root), "<project>")
    passed = not code and marker in output and not BAD.search(output)
    log.write_text(f"source={sha} exit={code} accepted={passed}\n" + output[-131072:])
    if not passed:
        raise SystemExit(f"{name} failed, see {log}\n{output[-1100:]}")
    print(output.strip().splitlines()[-1], flush=True)


def test(name, script, marker, *flags, home=None, gpu=False):
    if home is None:
        with tempfile.TemporaryDirectory(prefix="w4-fixture-campaign-w7-") as tmp:
            return test(name, script, marker, *flags, home=Path(tmp), gpu=gpu)
    mode = ["--headless"]
    if gpu:
        mode = ["--display-driver", "x11", "--rendering-driver", "vulkan",
                "--resolution", "960x444", "--disable-render-loop",
                "--disable-vsync", "--audio-driver", "Dummy"]
    if "/" not in script:
        script = PREFIX + script + ".gd"
    cmd = [GODOT, *mode, "--rendering-method", "mobile", "--fixed-fps", "60",
           "--script", script, "--", "--touch", "--disposable", "--life-test",
           "--story-test", *flags]
    execute(name, cmd, home, marker, 1200 if gpu else 360)


def historical(label, rev):
    with tempfile.TemporaryDirectory(prefix="w4-fixture-campaign-w7-") as tmp:
        writer, old, fresh = (Path(tmp) / part for part in ("writer", "old", "fresh"))
        (writer / "native").mkdir(parents=True)
        old.mkdir()
        for f in ("project.godot", "native/world_state.gd"):
            source = sp.check_output(["git", "show", rev + ":" + f], cwd=SOURCE)
            (writer / f).write_bytes(source)
        execute(label + "-write", [GODOT, "--headless", "--path", str(writer),
                "--script", str(root / "tools/release/legacy.gd"), "--", "--touch",
                "--legacy-fixture", "--write", label], old, "PASS historical writer " + label)
        [source] = old.glob("**/worlds/slot_01/*.json")
        dest = fresh / source.relative_to(old)
        dest.parent.mkdir(parents=True)
        dest.write_bytes(source.read_bytes())
        test(label, "migration", "MIGRATION_PASS " + label, home=fresh)
        if Path(str(dest) + ".original").read_bytes() != source.read_bytes():
            raise SystemExit("Original changed")


with tempfile.TemporaryDirectory(prefix="w4-fixture-campaign-w7-") as tmp:
    version = sp.check_output([GODOT, "--version"], env=isolated(tmp), text=True).strip()
if version != "4.7.2.stable.official.ed1daf0bf":
    raise SystemExit("Unexpected Godot: " + version)
print(sha, version)
for group in args.groups or GROUPS:
    if group == "legacy":
        for label, rev in WRITERS.items():
            historical(label, rev)
    elif group in ("wardrobe", "garage"):
        script = "closet" if group == "wardrobe" else "fleet"
        with tempfile.TemporaryDirectory(prefix="w4-fixture-campaign-w7-") as tmp:
            for resume in [False, True]:
                test(group + ("-continue" if resume else "-new"), script,
                     f"{script.upper()}_PASS resume={str(resume).lower()}",
                     "--title-menu", *(["--resume"] if resume else []), home=Path(tmp))
    elif group == "seams":
        test(group, "seams", "SEAMS_PASS", "--title-menu")
    elif group == "contacts":
        test(group, group, "LIVING_SCENE checks=34 failures=[]")
    elif group == "loops":
        test(group, group, "LOOPS_PASS cycles=10", "--title-menu")
    elif group == "cabin":
        test("sight", "sight", "OPTICS_PASS")
        test(group, "tools/mobility/cabin_reference.gd", "COCKPIT_REF_RESULT failures=0")
        test("feet", "tools/mobility/wave6/feet.gd", "FOOT_RESULT contacts=0 samples=864")
    elif group == "matrix":
        for rate in ["30", "60"]:
            test(group + rate, "tools/mobility/wave6/matrix.gd",
                 f"MATRIX_RESULT hz={rate} count=64 entry_sides=[32, 32] failed=0",
                 "--hz=" + rate)
    elif group == "phone":
        for size in ["960x444", "2436x1125"]:
            test(group + size, "tools/interface/photo_journal_reference.gd",
                 "failures=0", "--title-menu", "--window=" + size)
    elif group == "gpu":
        with tempfile.TemporaryDirectory(prefix="w4-fixture-campaign-w7-") as tmp:
            test(group, "sight", "PHOTO_BRIDGE_PASS", "--album", home=Path(tmp), gpu=True)
            test("album", "album", "ALBUM_RESTART_PASS", home=Path(tmp))
    else:
        parser.error("Unknown group " + group)
print("CONNECTED_PASS", args.groups or GROUPS)
