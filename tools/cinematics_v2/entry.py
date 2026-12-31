"""Compare isolated, preimported PR115 (audio quarantine only) and integrated copies."""
from pathlib import Path
import os, sys, json, tempfile, time, subprocess, statistics
probe=Path(__file__).with_name('startup.gd').resolve()
a,b,dest=map(lambda v:Path(v).resolve(),sys.argv[1:])
dest.mkdir(exist_ok=True,parents=True)
series={'A':[],'B':[]}
for i,side in enumerate('ABBAAB'):
    path=a if side=='A' else b
    with tempfile.TemporaryDirectory(prefix='campaign-cine-') as scratch:
        env=dict(os.environ,XDG_DATA_HOME=scratch,XDG_CACHE_HOME=scratch,XDG_CONFIG_HOME=scratch,
                 XDG_STATE_HOME=scratch,HOME=scratch,MALLOC_ARENA_MAX='2')
        cmd=['godot','--headless','--rendering-method','mobile','--fixed-fps','60','--script',str(probe),'--','--pc','--cine-test']
        p=subprocess.run(cmd,cwd=path,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=150)
    (dest/(str(i)+side+'.log')).write_text(p.stdout)
    assert p.returncode==0 and 'PASS entry' in p.stdout and not any(s in p.stdout for s in ['ERROR:','leaked at exit','still in use'])
    r=json.loads(next(x[6:] for x in p.stdout.splitlines() if x.startswith('ENTRY ')))
    assert r['director']==(side=='B') and r['roots']==1
    series[side].append(r)
    print(i,side,r,flush=True)
for side,runs in series.items():
    print(side,'medians', {k:statistics.median(r[k] for r in runs) for k in runs[0] if k.endswith('_ms')})
