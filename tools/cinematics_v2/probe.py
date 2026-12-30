"""Run an isolated debug check in the current imported, patched test copy."""
from pathlib import Path
import argparse, os, subprocess as sp, signal, tempfile, time, re
root=Path.cwd()
assert 'cutscene_director.gd' in (root/'native/main.gd').read_text()
assert 'assets/second-sky.mp3' not in (root/'native/main.gd').read_text()
assert sp.check_output(['godot','--version'],text=True).strip()=='4.7.2.stable.official.ed1daf0bf'
parser=argparse.ArgumentParser()
markers={'contract':'PASS contracts 40','render':'PASS render','mix_test':'PASS mix','movie_test':'PASS movie intro','capture':'PASS trailer samples'}
parser.add_argument('test',choices=markers)
parser.add_argument('--sha',required=True)
parser.add_argument('--shot')
parser.add_argument('--duration',type=float,default=5)
parser.add_argument('--portrait',action='store_true')
parser.add_argument('--size')
parser.add_argument('--timeout',type=int,default=600)
a=parser.parse_args()
assert re.fullmatch('[0-9a-f]{40}',a.sha)
assert not a.shot or a.test=='capture' and re.fullmatch('[a-z]+',a.shot)
out=root/'build/cine'
out.mkdir(parents=True,exist_ok=True)
(root/'build/.gdignore').touch()
name=a.shot or a.test
if a.portrait: name+='-vertical'
log=out/(name+'.log')
args=['--touch','--cine-test']
if a.shot: args+=['--shot='+a.shot,'--duration='+str(a.duration)]
if a.portrait: args+=['--portrait']
cmd=['godot','--rendering-method','mobile','--fixed-fps','60']
if a.shot or a.test in ('render','movie_test','mix_test'):
    size=a.size or ('640x360' if a.test=='render' else '96x64' if a.test=='mix_test' else '1080x1920' if a.portrait else '1920x1080')
    cmd=['xvfb-run','-a',*cmd,'--resolution',size,'--disable-vsync']
    if a.test=='render':
        cmd+=['--disable-render-loop','--audio-driver','Dummy']
    else:
        work=Path(tempfile.mkdtemp(prefix='frames-',dir=out))
        cmd+=['--write-movie',str(work/(name+'.png'))]
        print('Offline PNG/WAV',work.name,flush=True)
else: cmd+=['--headless']
cmd+=['--script','tools/cinematics_v2/'+a.test+'.gd','--',*args]
failure=re.compile('ERROR:|leaked at exit|still in use at exit|crashed with signal')
with tempfile.TemporaryDirectory(prefix='campaign-cine-') as home, log.open('w') as f:
    env=dict(os.environ,HOME=home,XDG_DATA_HOME=home,XDG_CONFIG_HOME=home,XDG_STATE_HOME=home,
             XDG_CACHE_HOME=home,CINE_SHA=a.sha,MALLOC_ARENA_MAX='2')
    started=time.monotonic()
    proc=sp.Popen(cmd,env=env,stdout=f,stderr=sp.STDOUT,start_new_session=True)
    try:
        while proc.poll() is None:
            if time.monotonic()-started>a.timeout or failure.search(log.read_text()):
                raise RuntimeError(log.read_text()[-1000:]+'\nTimeout or engine error')
            time.sleep(.5)
    finally:
        if proc.poll() is None: os.killpg(proc.pid,signal.SIGKILL);proc.wait()
data=log.read_text()
assert proc.returncode==0 and markers[a.test] in data and not failure.search(data),data[-1500:]
if '--write-movie' in cmd:
    assert len(list(work.glob('*.png')))>2 and next(work.glob('*.wav')).stat().st_size>256
print(a.sha,markers[a.test],'exit',proc.returncode,'wall',round(time.monotonic()-started,3))
