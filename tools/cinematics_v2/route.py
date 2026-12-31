"""Apply test-only waits to a COPY of PR115's two drivers in an isolated checkout."""
from pathlib import Path
import os, sys, tempfile, re, subprocess, time, signal
R=Path.cwd()
out=R/'build/cine'
out.mkdir(parents=True,exist_ok=True)
(out.parent/'.gdignore').touch()
assert 'CutsceneDirector' in (R/'native/campaign/field_book.gd').read_text()
WAIT="""
func movie():
	if not current_scene: return
	var reel=current_scene.get_node_or_null("CutsceneDirector")
	if not reel or reel.mode=="": return
	var name: String=reel.mode if reel.key=="" else reel.key
	print("BEGIN ",name," at ",reel.anchor," ",reel.track.get("anchor",""))
	var waited:=0
	while is_instance_valid(reel) and reel.mode!="":
		waited+=1
		assert(waited<rate*48,"film did not release")
		if reel.mode=="menu" or reel.mode=="intro":
			finger(Vector2(1,1),true,8) if reel.mode=="intro" else null
			if reel.mode=="menu" and reel.screen.buttons.has("play"):
				var pos:Vector2=reel.screen.buttons.play.get_center()
				finger(pos,true,8)
				finger(pos,false,8)
		await process_frame
	print("END ",name," ticks=",waited)
"""
def drivers():
    s=(R/'tools/campaign/journey.gd').read_text()
    s=s.replace('for j in n: await process_frame','for j in n:\n\t\tawait process_frame\n\t\tawait movie()',1)
    s=s.replace('assert(paused and ui.sheet=="LINE" and not story.opened.is_empty())','''if event=="credits":
		assert(not paused and save.id()=="free" and story.opened.is_empty())
		print("EP credits ",Engine.get_physics_frames()-began," ticks @",rate," -> free")
		return
	assert(paused and ui.sheet=="LINE" and not story.opened.is_empty())''',1)
    (out/'journey.gd').write_text(s+WAIT)
    f=(R/'tools/campaign/footsteps.gd').read_text().replace('res://tools/campaign/journey.gd','res://build/cine/journey.gd')
    (out/'footsteps.gd').write_text(f)
def run(label):
    walk=label=='continuous'
    rate=60 if label.endswith('60') else 30
    args=[] if label.startswith('depart') else ['--other'] if label.startswith('stay') else ['--together']
    if rate==30: args+=['--hz30']+([] if walk else ['--deep'])
    else: args+=['--keys']
    script='footsteps' if walk else 'journey'
    cmd=['godot','--headless','--rendering-method','mobile','--fixed-fps',str(rate),'--script',f'build/cine/{script}.gd','--','--touch' if rate==30 else '--pc','--story-test']+args
    log=out/(label+'.log')
    print('RUN',label,flush=True)
    with tempfile.TemporaryDirectory(prefix='campaign-cine-') as d, log.open('w') as f:
        env=dict(os.environ,HOME=d,XDG_DATA_HOME=d,XDG_CONFIG_HOME=d,XDG_CACHE_HOME=d,XDG_STATE_HOME=d,MALLOC_ARENA_MAX='2')
        p=subprocess.Popen(cmd,env=env,stdout=f,stderr=subprocess.STDOUT,start_new_session=True)
        try:
            start=time.monotonic()
            while p.poll() is None:
                if time.monotonic()-start>900 or re.search('ERROR:|leaked at exit|still in use at exit',log.read_text()):
                    raise RuntimeError(log.read_text()[-1400:])
                time.sleep(.3)
        finally:
            if p.poll() is None: os.killpg(p.pid,signal.SIGKILL);p.wait()
    s=log.read_text()
    expected='spool breach rooms passenger receiver reader coach catalogue archive lantern crossing express shift press mirror peal rift answer credits'.split()
    if '--deep' in args: expected+=['spool']
    assert not p.returncode and not re.search('ERROR:|leaked at exit|still in use at exit',s),s[-700:]
    assert re.findall(r'^EP (\w+) ',s,re.M)==expected
    end='chorus' if walk else label[:-2]
    assert ('chorus loads=1' if walk else 'PASS main.tscn '+end) in s
    assert all('END '+k in s for k in ['arrival','breach','signal','answer','credits'])
    assert 'MINI ferry' in s
    # Only --deep and the continuous route actually sit down. Keyboard runs stand.
    if walk or '--deep' in args: assert 'MINI 07' in s
    print('PASS',label,'seconds',round(time.monotonic()-start,2),flush=True)
if __name__=='__main__':
    drivers()
    for label in sys.argv[1:]: run(label)
