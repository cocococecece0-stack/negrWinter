"""All cases run in a fresh XDG tree. No export, network or working player slots."""
import argparse, os, subprocess, tempfile, re
from pathlib import Path
CASES={
    'slots':('build_audit/slots','PASS slot',60),
    'boot':('perf/boot_and_stream_v4/contracts','PASS blocked slots',60),
    'budget':('perf/boot_and_stream_v4/budget','PASS',60),
    'packs':('build_audit/packs','failed=0',60),
    'mix':('cinematics_v2/mix_test','PASS mix',60),
    'film':('build_audit/presentation','PASS presentation',60),
    'travel':('release/transition','PASS deferred',60),
    'road':('country/road_slot','PASS',30),
    'rooms':('interior_world/routes','fails=0',60),
    'route':('build_audit/rotation','PASS rotation',30)
}
def run():
    p=argparse.ArgumentParser()
    p.add_argument('project',type=Path)
    p.add_argument('out',type=Path)
    p.add_argument('cases',nargs='+',choices=CASES)
    a=p.parse_args()
    a.out.mkdir(parents=True,exist_ok=True)
    fails=0
    for name in a.cases:
        file,marker,hz=CASES[name]
        with tempfile.TemporaryDirectory(prefix='w4-fixture-campaign-') as user:
            env=dict(os.environ,W4_SHA=subprocess.check_output(['git','rev-parse','HEAD'],cwd=Path(__file__).resolve().parent,text=True).strip(),XDG_DATA_HOME=user,XDG_CONFIG_HOME=user,BOOT_FIXTURE=user)
            cmd=['godot','--headless','--rendering-method','mobile','--fixed-fps',str(hz),'--audio-driver','Dummy','--resolution','2436x1125',
                 '--script','tools/'+file+'.gd','--','--touch',*(['--cine-test'] if name in ('film','mix') else []),'--disposable','--release-qa']
            try:
                res=subprocess.run(cmd,cwd=a.project,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=170)
                data,rc=res.stdout,res.returncode
            except subprocess.TimeoutExpired as e:
                data,rc=(e.stdout or b''),124
            text=data.decode(errors='replace').replace(user,'<fixture>')
            (a.out/(name+'.log')).write_text('\n'.join(line.rstrip() for line in text.splitlines())+'\n')
            ok=not rc and marker in text and not re.search('ERROR:|SCRIPT ERROR|Assertion failed|instances were leaked|still in use',text)
            print(name,rc,'PASS' if ok else 'FAIL',flush=True)
            fails+=not ok
    raise SystemExit(int(bool(fails)))
if __name__=='__main__':run()
