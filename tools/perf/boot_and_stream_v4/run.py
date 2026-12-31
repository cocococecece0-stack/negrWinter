"""Prepare disposable editor projects. All game inputs and settings are isolated."""
import argparse, csv, hashlib, json, os, platform, shutil, subprocess, tempfile, threading, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
GODOT = shutil.which(os.getenv("GODOT", "godot"))
MAIN = "res://native/main.tscn"
SHELL = "res://native/core/boot/BootShell.tscn"


def stage(src, dst, candidate, probe=True):
    assert (src/'.godot/imported').is_dir(), 'Import the base first'
    dst.mkdir()
    for path in ('native','platform'):
        if (src/path).exists():
            shutil.copytree(src/path,dst/path)
    for path in ('project.godot','export_presets.cfg'):
        shutil.copy(src/path,dst)
    if candidate:
        (dst/'assets').mkdir()
        for asset in (src/'assets').iterdir():
            if asset.name!='cinematics_v2':
                (dst/'assets'/asset.name).symlink_to(asset.resolve(),target_is_directory=asset.is_dir())
        shutil.copytree(ROOT/'assets/cinematics_v2',dst/'assets/cinematics_v2')
    for path in (('.godot/imported',) if candidate else ('assets','.godot/imported')):
        (dst/path).parent.mkdir(exist_ok=True)
        (dst/path).symlink_to((src/path).resolve(),target_is_directory=True)
    for name in ('global_script_class_cache.cfg','uid_cache.bin'):
        if (src/'.godot'/name).exists():
            shutil.copy(src/'.godot'/name,dst/'.godot')
    if candidate:
        for path in ('native/core','platform/ios_launch','native/cinematics_v2'):
            shutil.copytree(ROOT/path,dst/path,dirs_exist_ok=True)
        for name in ('01-launch','02-live'):
            subprocess.run(['git','apply',str(ROOT/'docs/handoff/wave4/boot-audio'/(name+'.patch'))],cwd=dst,check=True)
    if not probe:
        return
    shutil.copy(HERE/'probe.gd',dst)
    config = dst/'project.godot'
    config.write_text(config.read_text()+'\n[autoload]\nBootProbe="*res://probe.gd"\n')
    main = dst/'native/main.gd'
    text = main.read_text()
    for anchor, event in [('func _ready():','main_ready_enter'),('add_child(city)','city_built'),
                          ('smoke = args.has("--smoke") or args.has("--motion-demo")','profile_read'),
                          ('add_child(music)','profile_done'),('ready_to_play = true','gameplay_ready'),
                          ('apply_quality()\n\tatmosphere()','scene_active')]:
        assert text.count(anchor)==1, anchor
        text = text.replace(anchor,anchor+'\n\tget_node("/root/BootProbe").mark("'+event+'")')
    main.write_text(text)


def trial(args, label, dst, out):
    shots = ''
    if args.shots:
        shots = str(out.with_suffix('.shots'))
        Path(shots).mkdir()
    mode = ['--headless'] if args.method=='headless' else ['--display-driver','x11','--rendering-method',args.method,
            '--rendering-driver','vulkan','--disable-vsync','--resolution',args.size]
    cmd = [GODOT,*mode,'--audio-driver','Dummy','--','--boot-probe']
    if args.method != 'forward_plus': cmd.append('--touch')
    if args.overlay: cmd.append('--boot-overlay')
    if args.warmup: cmd.append('--boot-warmup')
    rows = []
    with tempfile.TemporaryDirectory() as tmp, out.with_suffix('.log').open('w') as log:
        home = str(dst.parent/('user'+label[-1])) if args.reuse_home else tmp
        if args.legacy:
            slot=Path(home)/'godot/app_userdata/negrWinter — Час прилива/tide.cfg'
            slot.parent.mkdir(parents=True,exist_ok=True)
            if not slot.exists(): slot.write_text('[run]\nstage=0\nxp=0\nseals=[]\n')
            assert slot.read_text().startswith('[run]')
        env = dict(os.environ, BOOT_LEGACY='1' if args.legacy else '', XDG_DATA_HOME=home,XDG_CONFIG_HOME=home,BOOT_SHOTS=shots,BOOT_SECONDS=str(args.seconds))
        t0=time.monotonic_ns()
        p = subprocess.Popen(cmd,cwd=dst,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,env=env)
        expired = threading.Event()
        def expire():
            expired.set()
            p.kill()
        deadline = threading.Timer(args.timeout, expire)
        deadline.start()
        try:
            for line in p.stdout:
                receipt=(time.monotonic_ns()-t0)//1000
                log.write(line)
                log.flush()
                if line.startswith('BOOT4 '):
                    rows.append(dict(json.loads(line[6:]),external_us=receipt))
            status=p.wait()
        finally:
            deadline.cancel()
    text=out.with_suffix('.log').read_text()
    ok=status==0 and rows and rows[-1]['event']=='unload' and 'ERROR:' not in text and 'SCRIPT ERROR' not in text and 'instances were leaked' not in text
    result=dict(label=label,cmd=cmd,exit=status,success=bool(ok),timeout=expired.is_set(),events=rows)
    out.write_text(json.dumps(result,ensure_ascii=False)+'\n')
    print(label,status,bool(ok),{v['event']:v['external_us']//1000 for v in rows},flush=True)
    return result


def run():
    ap=argparse.ArgumentParser()
    ap.add_argument('source',type=Path,help='imported throwaway PR119 with v4 assets')
    ap.add_argument('out',type=Path)
    ap.add_argument('--order',default='ABBABAABAB')
    ap.add_argument('--method',choices=['mobile','forward_plus','headless'],default='mobile')
    ap.add_argument('--size',default='384x216')
    ap.add_argument('--seconds',type=int,default=10)
    ap.add_argument('--timeout',type=int,default=180)
    for flag in ('shots','overlay','warmup','legacy'):
        ap.add_argument('--'+flag,action='store_true')
    ap.add_argument('--reuse-home',action='store_true')
    args=ap.parse_args()
    args.out.mkdir(parents=True,exist_ok=False)
    info=dict(host=platform.platform(),editor=hashlib.sha256(Path(GODOT).read_bytes()).hexdigest(),
              version=subprocess.check_output([GODOT,'--version'],text=True).strip(),order=args.order,
              cache='process-cold, preimported, OS cache uncontrolled, project shader cache reused per arm, shared driver cache',
              user_data='reused within arm' if args.reuse_home else 'fresh',
              cpu=next((s for s in Path('/proc/cpuinfo').read_text().splitlines() if 'model name' in s),'unknown'))
    (args.out/'machine.json').write_text(json.dumps(info,indent=2))
    records=[]
    with tempfile.TemporaryDirectory(dir=args.out) as tmp:
        for arm in sorted(set(args.order)):
            stage(args.source,Path(tmp)/arm,arm=='B')
        for i,arm in enumerate(args.order):
            label=f'{i:02d}{arm}'
            records.append(trial(args,label,Path(tmp)/arm,args.out/(label+'.json')))
    with (args.out/'events.csv').open('w') as f:
        w=csv.writer(f)
        w.writerow(['trial','ok','event','engine_us','external_us'])
        for r in records:
            for e in r['events'] or [dict(event='failed',us=None,external_us=None)]:
                w.writerow([r['label'],r['success'],e['event'],e['us'],e['external_us']])
    if not all(r['success'] for r in records): raise SystemExit(1)


if __name__ == '__main__':
    run()
