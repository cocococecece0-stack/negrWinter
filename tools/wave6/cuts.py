"""Cold process interruptions on temporary profiles, no user data or exports."""
import argparse
import concurrent.futures
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
STEPS = ("stage", "original_stage", "original", "backup_stage", "rotate", "commit")
PHASES = ("prepare", *STEPS, *("profile_" + phase for phase in STEPS))
ERROR = re.compile(r"ERROR:|Assertion failed|instances were leaked|still in use")


def cut(pair):
    serial, phase = pair
    with tempfile.TemporaryDirectory(prefix="campaign-qa-cut-") as home:
        env = dict(os.environ, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home)
        cmd = ["godot", "--headless", "--script", "tools/wave6/cut.gd", "--",
               "--cut-qa", phase, str(serial)]
        log = Path(home) / "process.txt"
        with log.open("w") as out:
            writer = subprocess.Popen(cmd + ["write"], cwd=ROOT, env=env,
                                      stdout=out, stderr=subprocess.STDOUT)
            try:
                end = time.monotonic() + 25
                while time.monotonic() < end and writer.poll() is None:
                    trace = log.read_text()
                    if ERROR.search(trace):
                        raise RuntimeError(trace[-1400:])
                    if f"CUT {phase}" in trace.splitlines():
                        break
                    time.sleep(.016)
                else:
                    raise RuntimeError(f"missed cut {pair} {log.read_text()[-1400:]}")
            finally:
                writer.kill()
                writer.wait()
        if writer.returncode != -9:
            raise RuntimeError(f"writer exited before interrupted write {pair}")
        with log.open("w") as out:
            reader = subprocess.Popen(cmd + ["recover"], cwd=ROOT, env=env,
                                      stdout=out, stderr=subprocess.STDOUT)
            try:
                end = time.monotonic() + 25
                while reader.poll() is None:
                    if time.monotonic() > end or ERROR.search(log.read_text()):
                        raise RuntimeError(f"{pair} {log.read_text()[-1400:]}")
                    time.sleep(.02)
            finally:
                if reader.poll() is None:
                    reader.kill()
                    reader.wait()
        trace = log.read_text()
        if reader.returncode or ERROR.search(trace) or f"CUT_RECOVERED {phase} {serial} " not in trace:
            raise RuntimeError(f"{pair} {trace[-1400:]}")
        return dict(case=serial, phase=phase, writer=writer.returncode, reader=reader.returncode)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--rounds", type=int, choices=[1, 8], default=8)
    parser.add_argument("--first-save", action="store_true", help="Also interrupt first saves without a predecessor")
    args = parser.parse_args()
    jobs = [(i, phase) for i in range(args.rounds) for phase in PHASES]
    if args.first_save:
        jobs.extend((100+i, phase) for i in range(args.rounds)
                    for phase in ("prepare", "stage", "commit", "profile_stage", "profile_commit"))
    report = dict(revision=subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
                  engine=subprocess.check_output(["godot", "--version"], text=True).strip(), results=[])
    if not report["engine"].startswith("4.7.2.stable.official"):
        raise SystemExit("Expected Godot 4.7.2 official")
    args.out.parent.mkdir(exist_ok=True, parents=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        for row in pool.map(cut, jobs):
            report["results"].append(row)
            args.out.write_text(json.dumps(report, indent=2) + "\n")
    print(f'CUTS_PASS cases={len(report["results"])} paired_phases={len(PHASES)} first_phases={5 if args.first_save else 0} writer=-9 reader=0')
