"""Serial flight gate. Temporary profiles only. No build, network or capture."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
ERROR = re.compile(r"^(?:FAIL |SCRIPT ERROR|ERROR:)|ObjectDB instances .*leaked|resources still in use|Assertion failed", re.M)


def jobs():
    for rate in (30, 60):
        for zone in (-1, 0, 8, 9, 10):
            yield f"m{rate}_{zone}", "pilot", rate, zone, []
        for zone in (0, -1):
            yield f"c{rate}_{zone}", "cycles", rate, zone, []
            yield f"p{rate}_{zone}", "posture", rate, zone, []
        yield f"touch{rate}", "touch", rate, 0, []
    for zone in (-1, 0, 8, 9, 10):
        yield f"save{zone}", "restore", 30, zone, []
    yield "loop", "traverse", 30, 10, ["--long"]


def run(name, test, hz, zone, options, args):
    with tempfile.TemporaryDirectory(prefix="campaign-flight-") as home:
        env = dict(os.environ)
        for k in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_CACHE_HOME",
                  "HOME", "CFFIXED_USER_HOME", "APPDATA", "LOCALAPPDATA"):
            env[k] = home
        cmd = [args.godot, "--fixed-fps", str(hz), "--audio-driver", "Dummy", "--resolution", "2436x1125"]
        if args.watch:
            cmd += ["--rendering-method", "mobile"]
        else:
            cmd += ["--headless"]
        cmd += ["--script", f"tools/flight/{test}.gd", "--", "--touch", "--disposable", "--release-qa"]
        if args.watch:
            cmd.append("--watch")
        if hz == 30:
            cmd.append("--hz30")
        cmd += [f"--hz={hz}", f"--district={zone}"] + options
        dest = args.out / (name + ".log")
        print(name, *cmd, flush=True)
        with dest.open("w") as stream:
            try:
                result = subprocess.run(cmd, cwd=ROOT, env=env, stdout=stream,
                                        stderr=subprocess.STDOUT, timeout=args.timeout)
            except subprocess.TimeoutExpired:
                print("TIMEOUT", name, flush=True)
                return False
        trace = dest.read_text(errors="replace")
        good = result.returncode == 0 and "PILOT_PASS" in trace and not ERROR.search(trace)
        print(name, "PASS" if good else "FAILED", dest, flush=True)
        return good


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--only", default=".*", help="regular expression matched against the entire case ID")
    parser.add_argument("--timeout", type=int, default=900)
    parser.add_argument("--watch", action="store_true", help="live Vulkan Mobile viewport, no recording")
    parameters = parser.parse_args()
    chosen = [job for job in jobs() if re.fullmatch(parameters.only, job[0])]
    if not chosen or (parameters.watch and len(chosen) != 1):
        parser.error("select at least one case, exactly one with --watch")
    version = subprocess.check_output([parameters.godot, "--version"], text=True).strip()
    if version != "4.7.2.stable.official.ed1daf0bf":
        parser.error("expected Godot 4.7.2.stable.official.ed1daf0bf")
    parameters.out.mkdir(parents=True, exist_ok=True)
    results = [run(*job, parameters) for job in chosen]
    raise SystemExit(int(not all(results)))
