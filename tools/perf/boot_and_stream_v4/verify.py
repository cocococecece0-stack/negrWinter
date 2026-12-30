"""Use only in an editor checkout with a completed import. No exports or live slots."""
import argparse
import os
import shutil
import subprocess
import tempfile
from pathlib import Path
from run import GODOT, HERE, stage


def execute(project, log, script, marker, rate=30, flags=(), timeout=120):
    with tempfile.TemporaryDirectory() as home, log.open('w') as stream:
        cmd=[GODOT,'--headless','--fixed-fps',str(rate),'--script',script,'--','--touch','--release-qa',*flags]
        env=dict(os.environ,BOOT_FIXTURE=home,XDG_DATA_HOME=home,XDG_CONFIG_HOME=home)
        test=subprocess.run(cmd,cwd=project,env=env,stdout=stream,stderr=subprocess.STDOUT,timeout=timeout)
    text=log.read_text()
    if test.returncode or marker not in text or any(key in text for key in ('ERROR:', 'SCRIPT ERROR','instances were leaked')):
        raise RuntimeError(f'{log} {test.returncode} {text[-700:]}')
    print('OK',log.name,flush=True)


if __name__ == '__main__':
    ap=argparse.ArgumentParser()
    ap.add_argument('source',type=Path)
    ap.add_argument('out',type=Path)
    ap.add_argument('--release',action='store_true')
    ap.add_argument('--hint',action='store_true')
    ap.add_argument('--soak',action='store_true')
    args=ap.parse_args()
    args.out.mkdir(parents=True,exist_ok=False)
    with tempfile.TemporaryDirectory(dir=args.out) as tmp:
        dst=Path(tmp)/'sandbox'
        stage(args.source,dst,True,False)
        shutil.copytree(args.source/'tools/release',dst/'tools/release')
        for name in ('contracts','budget'):
            if (HERE/(name+'.gd')).exists():
                shutil.copy(HERE/(name+'.gd'),dst)
                execute(dst,args.out/(name+'.log'),name+'.gd','PASS ')
        if args.release:
            for test in ('transition','versions','roundtrip','revisit','recovery','slots','history'):
                execute(dst,args.out/(test+'.log'),'tools/release/'+test+'.gd','PASS ')
            for rate in (30,60):
                for name,path,flags in [('edge','soak',['--edges']),('lifecycle','lifecycle',[])]:
                    execute(dst,args.out/f'{name}{rate}.log','tools/release/'+path+'.gd','PASS ',rate,flags+[f'--hz{rate}'])
        if args.soak:
            execute(dst,args.out/'soak.log','tools/release/soak.gd','PASS 1200s plus 400s repeat',timeout=1200)
            subprocess.run(['python3',dst/'tools/release/stress.py','--out',args.out],check=True)

        if args.hint:
            hint=Path(tmp)/'hint'
            stage(args.source,hint,True,False,True)
            shutil.copy(HERE/'prefetch.gd',hint)
            for i,arm in enumerate('ABBA'):
                flags=['--boot-warmup'] if arm=='B' else []
                execute(hint,args.out/f'hint{i}{arm}.log','prefetch.gd','PASS map',flags=flags)
