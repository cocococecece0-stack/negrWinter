"""Interrupt only the child writing our own new temporary fixture."""
import json
import os
from pathlib import Path
import subprocess as sp
import tempfile
import time
from gate import ROOT, run, isolated, engine_version, ERROR

os.chdir(ROOT)
editor = os.getenv('GODOT', 'godot')
engine_version(editor)
logs = ROOT / 'build/qa/interruption'
logs.mkdir(exist_ok=True, parents=True)
cmd = [editor, '--headless', '--script', 'tools/release/recovery.gd', '--', '--release-qa']
results = []
for owner in ('sector', 'profile'):
    args = cmd + (['--profile'] if owner == 'profile' else [])
    for phase in ('stage', 'original_stage', 'original', 'backup_stage', 'rotate', 'commit'):
        name = owner+'-'+phase
        with tempfile.TemporaryDirectory() as home:
            env = isolated(home)
            log = logs/(name+'.log')
            with log.open('w') as out:
                child = sp.Popen(args+[phase], stdout=out, stderr=sp.STDOUT, env=env)
                try:
                    deadline = time.monotonic()+30
                    while time.monotonic()<deadline and child.poll() is None:
                        if log.stat().st_size > 1024**2:
                            raise RuntimeError(name+' oversized log')
                        text = log.read_text()
                        if ERROR.search(text):
                            raise RuntimeError(name+' engine error')
                        if 'CRASH_WINDOW '+phase in text.splitlines():
                            break
                        time.sleep(.03)
                    else:
                        raise RuntimeError(name+' writer stopped before marker')
                finally:
                    child.kill()
                    child.wait()
            if child.returncode != -9 or ERROR.search(log.read_text()):
                raise RuntimeError(name+' unexpected writer exit')
            expected = 'recover2' if phase=='commit' else 'recover1'
            result = run(args+[phase,expected], logs/(name+'-read.log'), env, 30,
                         'PASS interrupted writer '+expected+' '+phase)
            result.update(writer_exit=child.returncode)
            results.append(result)
            (logs/'cuts.json').write_text(json.dumps(results,indent=2)+'\n')
            print(name,child.returncode,result['status'],result['exit'],flush=True)
            if result['status']!='pass':
                raise SystemExit(1)
print('PASS 12 interrupted sector/profile writes')
