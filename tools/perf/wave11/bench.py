"""Run the same external driver on imported trees. Keep saves in disposable XDG.
Linux RSS/HWM are sampled outside Godot. Never conflate fixed-fps with FPS.
"""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time

HERE = Path(__file__).resolve().parent
BAD = re.compile(r'(^ERROR:|SCRIPT ERROR|SHADER ERROR|leaked at exit|still in use at exit|^FAIL |^WARNING: ObjectDB)', re.M)


def measure(tree, label, args):
    git = lambda *cmd: subprocess.check_output(["git", *cmd], cwd=tree, text=True).strip()
    sha = git("rev-parse", "HEAD")
    live = args.run == "sustain"
    script = HERE / "regions.gd"
    flags = ["--30hz"] if args.hz == 30 else []
    end = "W11_END"
    if live:
        flags.append("--sustain")
    elif args.run == "boot":
        script = HERE.parent / "wave9_slot6_route.gd"
        flags += ["--repeat", "--inventory"]
        end = "W9_EXIT []"
    elif args.run == "cycles":
        script = HERE / "cycles.gd"
        end = "W11_CYCLES_PASS"
    elif args.run == "links":
        script = HERE.parent / "wave9_slot6_reentry.gd"
        end = "W9_REGIONS []"
    cmd = ["godot", "--headless", "--max-fps" if live else "--fixed-fps", str(args.hz),
           "--rendering-method", "mobile", "--resolution", "1218x562", "--script", str(script),
           "--", "--interactive", "--touch", "--title-menu", "--disposable", *flags]
    name = f"{args.run}-{args.hz}-{label}"
    output = args.out / (name + ".log")
    samples = []
    peak = 0
    last = 0.
    dirty = git("status", "--porcelain", "--", "native", "assets", "project.godot")
    with tempfile.TemporaryDirectory(prefix="w4-fixture-menu-qa-campaign-") as slot, output.open("w") as log:
        start = time.monotonic()
        with subprocess.Popen(cmd, cwd=tree, stdout=log, stderr=subprocess.STDOUT,
                              env=dict(os.environ, XDG_DATA_HOME=slot)) as proc:
            while proc.poll() is None:
                elapsed = time.monotonic() - start
                if elapsed > (1280 if live else 260):
                    proc.kill()
                    proc.wait()
                    break
                try:
                    status = Path(f"/proc/{proc.pid}/status").read_text()
                except (FileNotFoundError, ProcessLookupError):
                    break
                rss = dict(re.findall(r"^(VmRSS|VmHWM):\s+(\d+)", status, re.M))
                if rss:
                    peak = max(peak, int(rss.get("VmHWM", 0)))
                    if elapsed - last >= (2. if live else .25):
                        samples.append([round(elapsed, 3), int(rss.get("VmRSS", 0))])
                        last = elapsed
                time.sleep(.2 if live else .035)
    text = output.read_text()
    ok = proc.returncode == 0 and end in text and not BAD.search(text)
    if args.run == "boot":
        ok = ok and text.count("FIELD_COUNTS") == 3
    if live:
        ok = ok and max([0] + list(map(int, re.findall("LIVE elapsed_s=(\\d+)", text)))) >= 900
    result = dict(sha=sha, changed_runtime=dirty, cmd=cmd, exit=proc.returncode,
                  elapsed_s=round(time.monotonic()-start, 3), peak_rss_kib=peak or None,
                  rss_kib=samples, ok=ok, intervals_us=[dict(stage=s, **{k:int(v) for k,v in
                  re.findall(r"(\w+)=(\d+)", row)}) for s,row in re.findall(r"^(?:FRAMES|DIST) (\S+) (.*)", text, re.M)])
    (args.out / (name + ".json")).write_text(json.dumps(result, indent=2) + "\n")
    print(name, sha[:12], "ok" if ok else "FAIL", proc.returncode, result["elapsed_s"], peak, flush=True)
    return ok


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--run", choices=("regions", "boot", "sustain", "cycles", "links"), default="regions")
    parser.add_argument("--hz", choices=(30, 60), default=30, type=int)
    parser.add_argument("trees", nargs="+", type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    results = [measure(t.resolve(), f"{i}-{t.resolve().name}", args) for i,t in enumerate(args.trees)]
    raise SystemExit(0 if all(results) else 1)
