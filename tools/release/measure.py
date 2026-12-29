"""Run identical camera fixtures against an imported checkout. Linux, xvfb-run and Godot 4.7.2."""
from pathlib import Path
import argparse
import csv
import os
import subprocess as sp
import tempfile
from gate import ROOT, run

parser = argparse.ArgumentParser()
parser.add_argument('checkout',type=Path)
parser.add_argument('out',type=Path)
parser.add_argument('points',nargs='+',help='s0 s8 s9 for seams, m0 m8 m9 m10 for Mobile, p0 etc for PC')
parser.add_argument('--require-stable', action='store_true')
args=parser.parse_args()
out=args.out.resolve()
out.mkdir(exist_ok=True, parents=True)
os.chdir(args.checkout)
editor=os.environ.get('GODOT','godot')
if not sp.check_output([editor,'--version'],text=True).startswith('4.7.2.stable.'):
    raise SystemExit('Expected Godot 4.7.2')
for point in args.points:
    profile, city = point[0],point[1:]
    if profile not in ('s','m','p') or city not in ('0','8','9','10'):
        raise SystemExit('Invalid point')
    cmd = [editor,'--headless'] if profile=='s' else ['xvfb-run','-a',editor,'--audio-driver','Dummy',
        '--disable-vsync','--resolution','480x270','--rendering-method','mobile' if profile=='m' else 'forward_plus']
    cmd += ['--fixed-fps','60','--script',str(ROOT/'tools/release/measure.gd'),'--','--release-qa']
    if profile!='p': cmd.append('--touch')
    if profile=='s': cmd.append('--seam')
    if args.require_stable: cmd.append('--require-stable')
    log=out/(point+'.log')
    with tempfile.TemporaryDirectory() as home:
        result=run(cmd+[city],log,dict(os.environ,XDG_DATA_HOME=home),360,'MEASURE_DONE '+city)
    print(result,flush=True)
    if result['status']!='pass': raise SystemExit(1)
    header = 'zone,frame,stream_us,rebuild' if profile=='s' else 'zone,frame,interval_us,draws,prim,shadow_prim,video_bytes,process_us,physics_us,static_bytes,nodes'
    rows=[line.split(',')[1:] for line in log.read_text().splitlines() if line.startswith(('FRAME,','SEAM,'))]
    if len(rows)!=(24 if profile=='s' else 12): raise SystemExit('incomplete sample')
    with (out/(point+'.csv')).open('w') as f:
        f.write(header+'\n')
        csv.writer(f,lineterminator='\n').writerows(rows)
