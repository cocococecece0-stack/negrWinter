"""Blender 5.3.1 background. Bake pose-only Actions in the Godot joint frame.
Usage: cloud.sh run /.../actions.py -- /.../takes.json
"""
import bpy
from mathutils import Euler, Quaternion, Vector
from math import sin, cos, pi, radians
from pathlib import Path
import sys, hashlib, json

out = Path(__file__).resolve().parents[2] / 'assets/animations/v2'
out.mkdir(exist_ok=True)
takes = json.loads(Path(sys.argv[-1]).read_text())
labels = 'hips chest head thigh_l shin_l boot_l thigh_r shin_r boot_r arm_l fore_l arm_r fore_r'.split()
dirs = ['f','fl','l','bl','b','br','r','fr']
axes = ((1,0,0),(0,1,0),(0,0,1))
clips = {}
scene = bpy.context.scene
scene.render.fps = 30
target = bpy.data.objects.new('Courier channel calibration', None)
scene.collection.objects.link(target)
target.animation_data_create()


def author(name, take, duration=None, heading=None, reverse=False):
    source = takes[take]
    frames = source['samples'][::(-1 if reverse else 1)]
    n = len(frames) if duration is None else round(duration*30)+1
    keys = [[] for _ in range(14)]
    for f in range(n):
        t = f/(n-1)
        envelope = sin(pi*t)
        x = t if duration is None else t*.44
        row = frames[round(x*(len(frames)-1))]
        q = [Quaternion((w,x,y,z)).normalized() for x,y,z,w in row[:13]]
        p = Vector(row[13])
        def bend(index, x=0., y=0., z=0.):
            q[index] = Euler((x,y,z)).to_quaternion() @ q[index]
        if heading is not None:
            # Reversing time reverses the stance stroke. Rotate thigh swing
            # about Y and recover a forward toe angle on side steps.
            a = heading
            rot = Quaternion(axes[1],a)
            for k in [3,6]:
                q[k] = rot @ q[k]
                bend(k+2,y=-a*.76)
                bend(k,z=(1 if k==6 else -1)*.07*abs(sin(a)))
            bend(0, y=.22*sin(a),z=.06*sin(heading)*cos(2*pi*t))
            bend(1, y=-.32*sin(a),z=-.08*sin(a))
            bend(2, y=.10*sin(a))
            p.x *= cos(a)
            p.z += .024*sin(a)*sin(2*pi*t)
            if reverse:
                bend(1,.14)
                bend(3,.105)
                bend(6,.105)
                bend(9,-.15)
                bend(11,-.15)
        elif name.startswith('pivot'):
            side = -1 if name.endswith('r') else 1
            a = (.82 if '180' in name else .44)*side*envelope
            bend(1, -.05*envelope, a)
            bend(2, y=.31*side*sin(2*pi*t))
            k = 3 if side>0 else 6
            bend(k,.42*envelope,-a*.36)
            bend(k+1,-.63*envelope)
            bend(k+2,.21*envelope)
            p.y -= .052*envelope
        elif name in ('start','brake','step'):
            bend(1, (-.32 if name=='start' else .26)*envelope)
            bend(9, .47*envelope)
            bend(11,-.47*envelope)
            p.y -= .056*envelope
            if name=='step':
                bend(3,.74*envelope)
                bend(4,-.91*envelope)
                bend(5,.17*envelope)
                p.y += .115*envelope
        elif name=='pockets':
            for k,side in [(9,-1),(11,1)]:
                q[k] = Euler((-.24,0.,side*.09)).to_quaternion()
                q[k+1] = Euler((.82,side*-.26,-side*.22)).to_quaternion()
            bend(1,-.07)
        elif name=='cold':
            bend(1,-.11,0.,.035*sin(t*12*pi))
            bend(2,-.19,.2*sin(t*2*pi))
        elif name=='scan':
            bend(1,y=.31*sin(t*2*pi))
            bend(2,y=.4*sin(t*2*pi))
        elif name=='roll':
            # Remove the travel of the source root even in a rolling take.
            p.z = max(-.05,min(.05,p.z))
        for i,v in enumerate(q+[p]):
            if i<13:
                v.normalize()
                if keys[i] and Quaternion(keys[i][-1]).dot(v)<0: v.negate()
            keys[i].append(tuple(v))
    # A separate Blender Action and slot per clip, no duplicated skin or mesh.
    action = bpy.data.actions.new(name)
    slot = action.slots.new('OBJECT',target.name)
    bag = action.layers.new('Pose').strips.new(type='KEYFRAME').channelbag(slot,ensure=True)
    for i,track in enumerate(keys):
        key = labels[i] if i<13 else 'pelvis_offset'
        target[key] = track[0]
        for channel in range(len(track[0])):
            curve = bag.fcurves.new(data_path=f'["{key}"]',index=channel)
            curve.keyframe_points.add(n)
            curve.keyframe_points.foreach_set('co',[item for k,v in enumerate(track) for item in (k,v[channel])])
            curve.update()
    assert len(bag.fcurves)==55
    path = duration or source['seconds']
    loops = source['loop'] and not duration
    data = []
    for i,track in enumerate(keys):
        c = 4 if i<13 else 3
        start = 4*i
        def sample(j):
            v = [bag.fcurves[start+k].evaluate(j) for k in range(c)]
            return v[1:]+v[:1] if i<13 else v
        seq = [sample(f) for f in range(n)]
        if loops: seq[-1] = seq[0] if i==13 or sum(a*b for a,b in zip(seq[0],seq[-1]))>=0 else [-x for x in seq[0]]
        data.append(seq)
    clips[name]=(take,1.0 if heading is not None else path,loops,data)


for role in takes:
    if role in ('walk','run','sprint','quiet'):
        for i,d in enumerate(dirs):
            angle = (i if i<=4 else i-8)*pi/4
            reverse = abs(angle)>pi*.51
            if reverse: angle += pi if angle<0 else -pi
            author(role+'_'+d,role,heading=angle,reverse=reverse)
    else:
        author(role,role)
for hand in ['l','r']:
    for arc in [90,180]:
        author(f'pivot{arc}_{hand}','breathe',.38 if arc==90 else .59)
author('pockets','breathe')
author('start','run',.32)
author('brake','walk',.39,reverse=True)
author('step','walk',.52)

lines=['[gd_resource type="AnimationLibrary" format=3]','']
manifest={}
for name,(take,seconds,loop,data) in clips.items():
    lines += [f'[sub_resource type="Animation" id="{name}"]',f'resource_name = "{name}"',
              f'length = {seconds:.7g}',f'loop_mode = {int(loop)}']
    for i,values in enumerate(data):
        prefix=f'tracks/{i}/'
        track=labels[i] if i<13 else 'hips'
        payload=', '.join(f'{v:.7g}' for j,row in enumerate(values)
                          for v in [seconds*j/(len(values)-1),1.,*row])
        for key,value in [('type','"rotation_3d"' if i<13 else '"position_3d"'),
                          ('path',f'NodePath("{track}")'),('interp',1),('enabled','true'),
                          ('loop_wrap',str(bool(loop)).lower()),('keys','PackedFloat32Array('+payload+')')]:
            lines.append(prefix+key+' = '+str(value))
    lines.append('')
    manifest[name]={k:v for k,v in takes[take].items() if k!='samples'}
    manifest[name].update(length=seconds,loop=bool(loop),frames=len(data[0]))
lines += ['[resource]','_data = {',',\n'.join(f'&"{name}": SubResource("{name}")' for name in clips),'}','']
dest=out/'courier.tres'
dest.write_text('\n'.join(lines))
(out/'sources.json').write_text(json.dumps(dict(blender=bpy.app.version_string,clips=manifest,
    sha256=hashlib.sha256(dest.read_bytes()).hexdigest()),indent=2,sort_keys=True)+'\n')
print('ACTIONS',len(clips),'from',len(takes),'geometry exported: 0')
