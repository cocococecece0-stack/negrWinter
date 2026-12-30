"""Reproduce campaign routes on Linux. Logs only, no media capture."""
import argparse
import os
from pathlib import Path
import re
import signal
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
FAIL = re.compile(r'(^| )ERROR:|SCRIPT ERROR|SHADER ERROR|Assertion failed|still in use|leaked at exit',re.M)


def check(cmd, env, log, marker, limit=240):
    print(log.stem,flush=True)
    with log.open('w') as output:
        proc = subprocess.Popen(cmd,cwd=ROOT,env=env,start_new_session=True,stdout=output,stderr=subprocess.STDOUT)
        deadline = time.monotonic()+limit
        try:
            while proc.poll() is None:
                if time.monotonic()>deadline or FAIL.search(log.read_text(errors='replace')):
                    raise RuntimeError(f'Timeout or engine error in {log}')
                time.sleep(.25)
        finally:
            if proc.poll() is None:
                os.killpg(proc.pid,signal.SIGKILL)
                proc.wait()
    text = log.read_text(errors='replace')
    if proc.returncode or marker not in text or FAIL.search(text):
        raise RuntimeError(f'Failed {log}, exit={proc.returncode}, expected {marker}')
    print(next(line for line in text.splitlines() if marker in line),flush=True)
    return text


def route(label, hz, opts, ending, live=False):
    walk = label == 'continuous'
    with tempfile.TemporaryDirectory(prefix='campaign-') as home:
        env=dict(os.environ,XDG_DATA_HOME=home,XDG_CONFIG_HOME=home,MALLOC_ARENA_MAX='2')
        cmd=['godot','--rendering-method','mobile','--fixed-fps',str(hz)]
        if live:
            cmd=['xvfb-run','-a',*cmd,'--audio-driver','Dummy','--disable-vsync',
                 '--disable-render-loop','--resolution','480x270']
            opts=[*opts,'--draw-live','--split']
        else:
            cmd.append('--headless')
        driver = 'footsteps' if walk else 'journey'
        cmd+=['--script',f'tools/campaign/{driver}.gd','--','--pc' if '--keys' in opts and not live else '--touch',
              '--story-test',*opts]
        if hz==30: cmd.append('--hz30')
        journal=''
        if live:
            for i,stage in enumerate(['spool','reader','lantern','press']):
                text=check(cmd,env,OUT/f'{label}-{i}.log','PASS act '+stage+' ->')
                if 'LIVE ' not in text: raise RuntimeError('No rendered world in '+stage)
                journal+=text
            if 'ending='+ending not in journal: raise RuntimeError('Wrong ending')
        else:
            marker = 'PASS continuous ' if walk else 'PASS main.tscn '+ending
            journal=check(cmd,env,OUT/(label+'.log'),marker,480 if walk else 240)
            if walk and 'chorus loads=1' not in journal: raise RuntimeError('Interrupted route')
        got=re.findall(r'^EP (\w+) ',journal,re.M)
        expected='spool breach rooms passenger receiver reader coach catalogue archive lantern crossing express shift press mirror peal rift answer credits'.split()
        if "--deep" in opts: expected.append("spool")  # first choice in slot 2
        if got!=expected: raise RuntimeError(f'Unexpected transitions {got}')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('suite',choices=['routes','mobile30','mobile60','extras','continuous','recovery'])
    args=parser.parse_args()
    version=subprocess.check_output(['godot','--version'],text=True).strip()
    if not version.startswith('4.7.2.stable.'): raise SystemExit(version)
    OUT=ROOT/'build'/'campaign'
    OUT.mkdir(parents=True,exist_ok=True)
    (OUT.parent/'.gdignore').touch()
    if args.suite=='routes':
        with tempfile.TemporaryDirectory(prefix='campaign-') as home:
            check(['godot','--headless','--script','tools/campaign/ledger.gd'],
                  dict(os.environ,XDG_DATA_HOME=home),OUT/'ledger.log','PASS ledger')
        for hz in [30,60]:
            for end,flags in [('depart',[]),('stay',['--other']),('chorus',['--together'])]:
                mode=['--deep'] if hz==30 else ['--keys']
                route(end+str(hz),hz,mode+flags,end)
    elif args.suite=='recovery':
        with tempfile.TemporaryDirectory(prefix='campaign-') as home:
            check(['godot','--headless','--rendering-method','mobile','--fixed-fps','30',
                   '--script','tools/campaign/recovery.gd','--','--touch','--story-test','--hz30'],
                  dict(os.environ,XDG_DATA_HOME=home,XDG_CONFIG_HOME=home),OUT/'recovery.log','PASS recovery')
    elif args.suite=='continuous':
        route('continuous',30,['--together'],'chorus')
    elif args.suite=='extras':
        route('repair',30,['--recover','--other'],'chorus')
        route('escort',30,['--walk','--together'],'chorus')
    elif args.suite=='mobile30':
        route('mobile30',30,['--together'],'chorus',True)
    else:
        route('mobile60',60,['--keys','--together'],'chorus',True)
