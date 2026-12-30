"""Two frozen writers. No fixture is copied into a real Godot profile."""
from pathlib import Path
import os
import subprocess as sp
import tempfile
from gate import ROOT, run, isolated, engine_version

os.chdir(ROOT)
engine_version(os.getenv('GODOT','godot'))
out = ROOT/'build/qa/legacy'
out.mkdir(exist_ok=True,parents=True)
for label, rev in [('PR92','d41a5850714825d03b82502f1ef1884379f2a01f'),
                   ('PR99','587f600568607740597d1d82ce37dadb12378cb4')]:
    with tempfile.TemporaryDirectory() as temp:
        project = Path(temp)/'writer'
        (project/'native').mkdir(parents=True)
        for name in ('project.godot','native/world_state.gd'):
            (project/name).write_bytes(sp.check_output(['git','show',rev+':'+name]))
        homes = [Path(temp)/stage for stage in ('historical','current')]
        for home,writer in zip(homes,(True,False)):
            home.mkdir(exist_ok=True)
            env = isolated(str(home))
            cmd=[os.getenv('GODOT','godot'),'--headless','--path',str(project if writer else ROOT),
                 '--fixed-fps','60','--script',str(ROOT/'tools/release/legacy.gd'),'--','--touch','--legacy-fixture']
            if writer: cmd.append('--write')
            marker = 'PASS historical writer ' if writer else 'PASS legacy via title, all cities, rewrite and reload '
            result=run(cmd+[label],out/(label+('-write' if writer else '-read')+'.log'),env,120,marker+label)
            print(result, flush=True)
            if result['status']!='pass': raise SystemExit(1)
            if writer:
                [source] = home.glob('**/worlds/slot_01/*.json')
                original = source.read_bytes()
                slot = homes[1]/source.relative_to(home)
                slot.parent.mkdir(parents=True)
                slot.write_bytes(original)
            elif slot.with_suffix('.json.original').read_bytes() != original:
                raise SystemExit(f'{label}: migration changed the original sector')
            else:
                print(label, 'verified original', len(original), 'bytes')
print('PASS historical migrations PR92 PR99')
