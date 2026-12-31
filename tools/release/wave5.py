"""Local integration gate. Requires the imported Godot project. Never builds a package."""
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
ERRORS = re.compile(r"ERROR:|Assertion failed|FAIL|instances were leaked|still in use")
failed = []
BASE = "7f9b8d3e7a07ce85c89cd3ceef7c17d9b5044bfa"


INTERIORS = frozenset({
    "morozov/flat01", "morozov/flat02", "morozov/shop", "morozov/workshop",
    "aurelia/0", "aurelia/1", "aurelia/2", "aurelia/3", "aurelia/aurelia_exhibit_8200_200",
    "xinhai/0", "xinhai/1", "xinhai/2", "xinhai/3", "xinhai/tea",
    "noctis/0", "noctis/1", "noctis/2",
})


def interior_report(trace):
    # Streamed household/repair objects add ID checks. Guard the authored
    # coverage, not an exact incidental count of every registered instance.
    reports = re.findall(r"^INTERIOR_ROUTES rooms=(\d+) inputs=(\d+) seats=(\d+) checks=(\d+) fails=(\d+)$",
                         trace, re.M)
    if len(reports) != 1:
        return False
    rooms, actions, seats, checks, errors = map(int, reports[0])
    visited = re.findall(r"^ROOM (\S+) ", trace, re.M)
    return (rooms == len(visited) == len(INTERIORS) and set(visited) == INTERIORS
            and actions >= 94 and seats >= 13 and checks >= 954 and errors == 0)


def check(case, marker, folder, *options, rate=60):
    env = dict(os.environ, XDG_DATA_HOME=folder, XDG_CONFIG_HOME=folder)
    for name in ("OUT", "NW_FRAMES", "NW_LIVING_MEDIA", "W4_SHOTS"):
        env.pop(name, None)
    cmd = ["godot", "--headless", "--rendering-method", "mobile", "--fixed-fps", str(rate),
           "--resolution", "2436x1125", "--script", f"{case}.gd" if case.startswith("native/") else f"tools/{case}.gd",
           "--", "--touch", "--disposable", *options]
    if rate == 30:
        cmd.append("--hz30")
    print("RUN", case, rate, *options, flush=True)
    run = subprocess.run(cmd, cwd=ROOT, env=env, timeout=180, text=True,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print(run.stdout, end="", flush=True)
    matched = marker(run.stdout) if callable(marker) else marker in run.stdout
    if run.returncode or not matched or ERRORS.search(run.stdout):
        failed.append((case, rate, options))
        print("FAILED", failed[-1], flush=True)


def main():
    version = subprocess.check_output(["godot", "--version"], text=True).strip()
    if not version.startswith("4.7.2."):
        raise SystemExit(f"Expected 4.7.2, got {version}")
    subprocess.run(["git", "merge-base", "--is-ancestor", BASE, "HEAD"], cwd=ROOT, check=True)
    sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    print("HEAD", sha, version, flush=True)
    with tempfile.TemporaryDirectory(prefix="campaign-qa-restart-") as tmp:
        check("wave5/restart", "W5_RESTART_PASS autosave", tmp, "--interactive")
        check("wave5/restart", "W5_RESTART_PASS resume", tmp, "--interactive", "--resume")
    for case, marker in [("wave5/causality", "W5_DAG_PASS"), ("wave5/slots", "W5_SLOTS_PASS")]:
        with tempfile.TemporaryDirectory(prefix="campaign-qa-sector-") as tmp:
            check(case, marker, tmp)
    with tempfile.TemporaryDirectory(prefix="campaign-qa-flight-") as tmp:
        check("native/tests/flight_integration", "NATIVE FLIGHT PASS", tmp)
    for hz in (30, 60):
        with tempfile.TemporaryDirectory(prefix="campaign-qa-input-") as tmp:
            check("people_v4/input", "Input failures 0", tmp, rate=hz)
        with tempfile.TemporaryDirectory(prefix="campaign-qa-commute-") as tmp:
            check("wave5/commute", f"W5_COMMUTE_PASS hz={hz} cycles=10", tmp, "--interactive", rate=hz)
        with tempfile.TemporaryDirectory(prefix="campaign-qa-regions-") as tmp:
            check("wave5/regions", f"W5_REGIONS_PASS hz={hz}", tmp, rate=hz)
    with tempfile.TemporaryDirectory(prefix="campaign-qa-interiors-") as tmp:
        check("interior_world/routes", interior_report, tmp)
    if failed:
        raise SystemExit(f"Wave 5 failed checks {failed}")
    print("PASS Wave 5", sha)


if __name__ == "__main__":
    main()
