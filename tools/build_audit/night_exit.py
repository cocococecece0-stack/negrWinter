"""Run the production UI route and evaluate the *whole* shutdown log."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import tempfile

BAD = re.compile(r"ERROR:|Assertion failed|Leaked instance:|instances were leaked|still in use|CRASH")
COMMAND = ["godot", "--headless", "--verbose", "--fixed-fps", "60",
           "--resolution", "2436x1125", "--script",
           "native/interface/qa/wave4/night_navigation.gd", "--",
           "--touch", "--disposable", "--interactive"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--cycles", type=int, default=10)
    args = parser.parse_args()
    if args.cycles < 1:
        parser.error("positive --cycles required")
    args.out.mkdir(parents=True, exist_ok=True)
    if subprocess.check_output(["godot", "--version"], text=True).strip() != "4.7.2.stable.official.ed1daf0bf":
        raise SystemExit("Expected pinned Godot")
    failed = []
    for i in range(args.cycles):
        with tempfile.TemporaryDirectory(prefix="w4-fixture-campaign-") as home:
            env = dict(os.environ, XDG_CONFIG_HOME=home, XDG_DATA_HOME=home, HOME=home)
            for var in ("OUT", "NW_FRAMES", "NW_LIVING_MEDIA", "W4_SHOTS"):
                env.pop(var, None)
            log = args.out / f"night-{i:02d}.log"
            with log.open("wb") as sink:
                try:
                    rc = subprocess.run(COMMAND, stdout=sink, stderr=subprocess.STDOUT,
                                        timeout=180, env=env).returncode
                except subprocess.TimeoutExpired:
                    rc = 124
            text = log.read_text(errors="replace")
            errors = BAD.findall(text)
            ok = rc == 0 and "NIGHT_NAV_PASS" in text and not errors
            print(i, "PASS" if ok else "FAIL", rc, errors[:4], flush=True)
            if not ok:
                failed.append(i)
    return int(bool(failed))


if __name__ == "__main__":
    raise SystemExit(main())
