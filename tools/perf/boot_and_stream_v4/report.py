"""Retain unsuccessful runs in the denominator. Use nearest-rank tails, no extrapolation."""
import json, math, statistics, sys
from pathlib import Path

root=Path(sys.argv[1])
trials=[json.loads(p.read_text()) for p in sorted(root.glob('[0-9][0-9][AB].json'))]
assert trials
def distribution(values):
    if not values:return None
    return dict(n=len(values),median=statistics.median(values),p95=sorted(values)[math.ceil(len(values)*.95)-1],worst=max(values))
out={}
for arm in 'AB':
    runs=[r for r in trials if r['label'][-1]==arm]
    events=[{e['event']:e for e in r['events']} for r in runs if r['success']]
    obj={'attempts':len(runs),'ok':len(events),'failed':[r['label'] for r in runs if not r['success']]}
    for key in ('first_draw','world_draw','accepted','first_tick','world_tick'):
        obj[key+'_ms']=distribution([e[key]['external_us']/1000 for e in events if key in e])
    for a,b in [('main_ready_enter','city_built'),('activation_start','activation_end'),('scene_active','world_draw'),('link_start','link_end')]:
        obj[a+'..'+b+'_ms']=distribution([(e[b]['us']-e[a]['us'])/1000 for e in events if a in e and b in e])
    frames=[dt/1000 for e in events for dt in e['done']['detail']['frames_us']]
    obj['interval_ms']=distribution(frames)
    for k in ('primitives','draws','gpu_bytes','static'):
        obj[k]=distribution([e['done']['detail']['end'][k] for e in events if k in e['done']['detail']['end']])
    out[arm]=obj
    print(arm,obj)
(root/'summary.json').write_text(json.dumps(out,indent=2)+'\n')
