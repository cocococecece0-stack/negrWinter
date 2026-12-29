"""Interrupt only the child writing our own new temporary fixture."""
import os
from pathlib import Path
import subprocess as sp
import tempfile
import time
from gate import ROOT, run, ERROR

os.chdir(ROOT)
logs = ROOT / 'build/qa/interruption'
logs.mkdir(exist_ok=True, parents=True)
cmd = [os.getenv('GODOT','godot'), '--headless', '--script', 'tools/release/recovery.gd', '--', '--release-qa']
for phase in ('stage','rotate','commit'):
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ, HOME=home, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home, CFFIXED_USER_HOME=home)
        log = logs/(phase+'.log')
        with log.open('w') as out:
            child = sp.Popen(cmd+[phase], stdout=out, stderr=sp.STDOUT, env=env)
            try:
                deadline = time.monotonic()+20
                while time.monotonic()<deadline and child.poll() is None:
                    text = log.read_text()
                    if ERROR.search(text):
                        raise RuntimeError(text)
                    if 'CRASH_WINDOW '+phase in text:
                        break
                    time.sleep(.03)
                else:
                    raise RuntimeError(log.read_text() or 'writer stalled')
            finally:
                child.kill()
                child.wait()
        expected = 'recover2' if phase=='commit' else 'recover1'
        result = run(cmd+[expected], logs/(phase+'-read.log'), env, 20, 'PASS interrupted writer '+expected)
        print(phase, child.returncode, result)
        if result['status']!='pass':
            raise SystemExit(1)
