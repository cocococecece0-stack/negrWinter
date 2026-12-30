"""Decompose switches in isolated native copies. PR118 soak body and assertions are common to both."""
import argparse,math,os,shutil,statistics,subprocess,tempfile,json
from pathlib import Path
from run import GODOT,stage


def inject(dst):
    src=dst/'native/morozov_districts.gd'
    data=src.read_text()
    def add(anchor, statement, before=False):
        nonlocal data
        assert data.count(anchor)==1,anchor
        data=data.replace(anchor,(statement+'\n'+anchor if before else anchor+'\n'+statement))
    add('\tif next == center: return','''	var t4 := Time.get_ticks_usec()
	var n4 := get_tree().get_node_count()
	var cache4 := canal.roofs.blocks.modules.size()
	var r4 := Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)''')
    add('\t\t\ttiles.erase(key)','\tvar detach4 := Time.get_ticks_usec()')
    add('\t\t\tif not tiles.has(key): _build(key)','\tvar tiles4 := Time.get_ticks_usec()')
    add('\thorizon.move(center)','\tvar water4 := Time.get_ticks_usec()', True)
    add('\thorizon.move(center)','''	var stop4 := Time.get_ticks_usec()
	print("COST,",Engine.get_physics_frames(),",",district,",",center.x,",",center.y,",",
		detach4-t4,",",tiles4-detach4,",",water4-tiles4,",",stop4-water4,",",stop4-t4,",",
		canal.roofs.blocks.modules.size()-cache4,",",get_tree().get_node_count()-n4,",",
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)-r4)''')
    src.write_text(data)
    src=dst/'native/xinhai.gd'
    data=src.read_text()
    add('func build(city, body, lots: Array):','\tvar cell_begin := Time.get_ticks_usec()\n\tvar facade_us := 0')
    add('\t\t\troofs.blocks.block(city,body,towers,street,center,height,hall,plan)','\t\t\tvar front4 := Time.get_ticks_usec()', True)
    add('\t\t\troofs.blocks.block(city,body,towers,street,center,height,hall,plan)','\t\t\tfacade_us += Time.get_ticks_usec()-front4')
    add('\tbody.get_child(-1).name = "CanalTowers"','''	print("CANAL,",Engine.get_physics_frames(),",",cell.x,",",cell.y,",",facade_us,",",Time.get_ticks_usec()-cell_begin)''')
    src.write_text(data)
    # Time existing transactions. Scope the change to the working copies only.
    src=dst/'tools/release/soak.gd'
    data=src.read_text()
    a='\t\t\tassert(demo.world.save_world() and demo.world.events.size()<=demo.world.history_limit)'
    add(a,'\t\t\tvar save4 := Time.get_ticks_usec()',True)
    add(a,'\t\t\tprint("SAVE,",lap,",",zone,",",Time.get_ticks_usec()-save4)')
    src.write_text(data)


def describe(log):
    lines=log.read_text().splitlines()
    def rows(tag):
        return [list(map(int,line.split(',')[1:])) for line in lines if line.startswith(tag+',')]
    def dist(a):
        if not a: return None
        return [len(a),statistics.median(a),sorted(a)[math.ceil(len(a)*.99)-1],max(a)]
    intervals=[v for row in rows('TICKS') for v in row[2:]]
    sectors=rows('SECTOR')
    assert len(intervals)==48000 and len(sectors)==376 and len(rows('ATLAS'))==44
    assert 'SCRIPT ERROR' not in log.read_text() and 'ERROR:' not in log.read_text()
    costs=any(s.startswith('COST,') for s in lines)
    # Last stream record before each SECTOR print belongs to that actual walking edge.
    aligned=[]
    for line in lines:
        if line.startswith('COST,'): current=list(map(float,line.split(',')[1:]))
        if line.startswith('SECTOR,'):
            lap,zone,tick,dt,x,z,_=map(int,line.split(',')[1:])
            assert current[1:4]==[zone,x,z]
            aligned.append([lap,zone,tick,dt,*current])
    worst=max(aligned,key=lambda v:v[3]) if costs else None
    return dict(steps=dist(intervals),crossing=dist([s[3] for s in sectors]),
                atlas=dist([a[2] for a in rows('ATLAS')]),save=dist([s[-1] for s in rows('SAVE')]),
                worst=worst,canal_detail=[c for c in rows('CANAL') if worst and c[0]==worst[4]],
                top10=sorted(aligned,key=lambda v:-v[3])[:10],
                warm_canal=[s for s in aligned if s[1:3]==[9,53]],
                result=[s for s in lines if s.startswith(('FAIL','PASS 1200','LIVE,unload'))])


if __name__=='__main__':
    ap=argparse.ArgumentParser()
    ap.add_argument('base',type=Path)
    ap.add_argument('old',type=Path)
    ap.add_argument('out',type=Path)
    ap.add_argument('--order',default='BA')
    args=ap.parse_args()
    args.out.mkdir(parents=True,exist_ok=False)
    for index,arm in enumerate(args.order):
        with tempfile.TemporaryDirectory(dir=args.out) as tmp:
            dst=Path(tmp)/'project'
            stage(args.old if arm=='A' else args.base,dst,False,False)
            if arm=='C':
                repo=Path(__file__).resolve().parents[3]
                shutil.copytree(repo/'native/core/perf',dst/'native/core/perf',dirs_exist_ok=True)
                subprocess.run(['git','apply',str(repo/'docs/handoff/boot_perf_v4/yard.patch')],cwd=dst,check=True)
                yard=dst/'native/xinhai_shipyard.gd'
                yard.write_text(yard.read_text().replace('build_queue.finish(meshes)',
                    'build_queue.finish(meshes)\n\tprint("WARM,",build_queue.staged,",",build_queue.peak_us)'))
            shutil.copytree(args.base/'tools/release',dst/'tools/release')
            inject(dst)
            log=args.out/f'{index}{arm}.log'
            with log.open('w') as stream:
                code=subprocess.run([GODOT,'--headless','--fixed-fps','30','--script','tools/release/soak.gd','--',
                    '--touch','--release-qa'],cwd=dst,stdout=stream,stderr=subprocess.STDOUT,timeout=900,
                    env=dict(os.environ,XDG_DATA_HOME=tmp,XDG_CONFIG_HOME=tmp)).returncode
            report=describe(log)
            report['exit']=code
            log.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n')
            print(arm,code,report['steps'],report['worst'],flush=True)
            if arm!='A': assert code==0
