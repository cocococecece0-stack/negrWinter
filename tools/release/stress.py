"""Summarise a gate.py soak log. Also run the same probes on another imported checkout."""
import argparse
import json
import math
import os
from pathlib import Path
from statistics import median
import subprocess as sp
import tempfile

from gate import ROOT, engine_version, isolated, run


def distribution(values):
    v = sorted(values)
    return dict(n=len(v), p50=median(v), p95=v[math.ceil(len(v)*.95)-1],
                p99=v[math.ceil(len(v)*.99)-1], worst=v[-1])


def soak(log):
    lines = log.read_text().splitlines()
    def rows(tag):
        return [line.split(',')[1:] for line in lines if line.startswith(tag+',')]
    def ints(tag):
        return [list(map(int, row)) for row in rows(tag)]
    ticks = ints('TICKS')
    crossings = ints('SECTOR')
    atlas = ints('ATLAS')
    drain = ints('DRAIN')
    states = rows('SOAK')
    live = rows('LIVE')
    expected = [(lap,zone) for lap in range(4) for zone in range(11)]
    for group in (ticks,atlas,drain,states):
        if [(int(t[0]),int(t[1])) for t in group] != expected:
            raise ValueError('missing or out-of-order sectors')
    if not all(len(t)==(1202 if t[1]<8 else 802) for t in ticks):
        raise ValueError('missing physics intervals')
    if (len(crossings)<300 or drain[-1][-1]!=5*len(crossings) or any(t[2] for t in drain)
            or int(states[32][2])<36000 or int(states[-1][2])<48000
            or any(float(t[4]) for t in states) or len(rows('EDGE'))!=24
            or not any(s.startswith('PASS 1200s plus 400s repeat') for s in lines)):
        raise ValueError('incomplete soak, retirement or queue failure')
    out = {}
    for lap,group in [(0,'first'),(3,'hot'),(None,'all')]:
        def select(values):
            return [row for row in values if lap is None or row[0]==lap]
        by_zone = select(ticks)
        data = [(dt,i,z,t) for i,z,*us in by_zone for t,dt in enumerate(us)]
        out[group] = dict(
            physics_wall_us=distribution(d[0] for d in data),
            crossing_us=distribution(d[3] for d in select(crossings)),
            atlas_us=distribution(d[2] for d in select(atlas)),
            worst_ticks_us_lap_zone_tick=sorted(data,reverse=True)[:10],
            worst_crossings_lap_zone_tick_us_xy_queue=sorted(select(crossings),key=lambda t:-t[3])[:10],
            worst_atlas_lap_zone_us_queue=sorted(select(atlas),key=lambda t:-t[2])[:10],
            sectors={z:distribution(us) for i,z,*us in by_zone} if lap is not None else {})
    out.update(steps=int(states[-1][2]), metres=float(states[-1][-2]), changes=len(crossings),
               released=drain[-1][-1], max_queue=max(drain[-1][-2],max(a[3] for a in atlas)),
               max_zone_rss_kib=max(int(v[1]) for v in live if v[0].startswith('lap')),
               unloads={v[0]:dict(zip(('rss_kib','static_bytes','nodes','resources','orphans','video_bytes'),
                                      map(float,v[1:]),strict=True)) for v in live if v[0].startswith('unload')})
    if len(out['unloads'])!=3 or any(v['nodes']!=1 or v['orphans']!=0 for v in out['unloads'].values()):
        raise ValueError('teardown leaked nodes')
    log.with_suffix('.json').write_text(json.dumps(out,indent=2)+'\n')
    print('PASS stress',out['steps'],out['changes'],out['released'],out['all']['physics_wall_us'])


def probe(checkout, out):
    out=out.resolve()
    out.mkdir(exist_ok=True,parents=True)
    os.chdir(checkout)
    editor=os.getenv('GODOT','godot')
    version=engine_version(editor)
    sha=sp.check_output(['git','rev-parse','HEAD'],text=True).strip()
    tests=[('versions',60,'PASS incompatible'),('roundtrip',60,'PASS same-tick'),
           ('revisit',60,'PASS resident express'),('edges-30',30,'PASS district holds 30'),
           ('edges-60',60,'PASS district holds 60'),('soak',30,'PASS 1200s plus 400s repeat')]
    report=[]
    for name,rate,marker in tests:
        edges=name.startswith('edges-')
        spec='soak' if edges else name
        log=out/(name+'.log')
        with tempfile.TemporaryDirectory() as home:
            cmd=[editor,'--headless','--fixed-fps',str(rate),'--script',str(ROOT/'tools/release'/(spec+'.gd')),
                 '--','--touch','--release-qa']
            if edges:
                cmd += ['--edges','--hz'+str(rate)]
            res=run(cmd,log,isolated(home),900,marker)
        res.update(engine=version,sha=sha,seed=9901)
        report.append(res)
        (out/'probes.json').write_text(json.dumps(report,indent=2)+'\n')
        print(name,res['status'],res['exit'],flush=True)
        if name=='soak' and res['status']=='pass':
            soak(log)
    return int(any(r['status']!='pass' for r in report))


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--checkout',type=Path)
    parser.add_argument('--out',type=Path,default=Path('build/qa/soak'))
    args=parser.parse_args()
    if args.checkout:
        raise SystemExit(probe(args.checkout,args.out))
    soak(args.out/'soak.log')
