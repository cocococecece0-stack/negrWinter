"""Run eleven separate Godot processes against the same disposable sector."""
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
godot = os.getenv("GODOT", "godot")
assert subprocess.check_output([godot, "--version"], text=True).strip() == "4.7.2.stable.official.ed1daf0bf"
with tempfile.TemporaryDirectory(prefix="campaign-w5-restart-") as temp:
    (Path(temp) / "OWNED").touch()
    env = dict(os.environ)
    env.update({name: temp for name in ("HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME")})
    for i in range(11):
        proc = subprocess.run([godot, "--headless", "--script", "tools/living_v4/restart.gd",
                               "--", "--disposable", str(i)], env=env, cwd=ROOT,
                              text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90)
        mark = f"W5_RESTART_PASS process={i} seq=3 anchored=1"
        if proc.returncode or mark not in proc.stdout or any(token in proc.stdout for token in
                ("ERROR:", "Assertion failed", "leaked at exit", "still in use")):
            raise SystemExit(proc.stdout.replace(temp,"<isolated>")[-2048:] or "No restart marker")
        print(mark, flush=True)
