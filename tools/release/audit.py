"""Read tracked inputs and imported destinations without mutating UIDs."""
from pathlib import Path
import collections
import json
import hashlib
import os
import re
import subprocess as sp
from gate import ROOT
from references import check_ref, inspect_input, local

os.chdir(ROOT)
tracked = {Path(f) for f in sp.check_output(['git','ls-files','-z'],text=True).split('\0') if f}
inputs = [p for p in tracked if p.parts[0] in ('assets','native')]
problems = []
uid = {}
types = collections.Counter()
maps = collections.Counter()
references = 0
valid_inputs = []
for p in sorted(inputs):
    issue = inspect_input(ROOT,p,tracked,uid)
    if issue:
        problems.append(issue)
    else:
        valid_inputs.append(p)
for p in valid_inputs:
    types[p.suffix]+=1
    if p.suffix in {'.jpg','.png','.glb','.obj','.webp','.gltf','.hdr','.ogg','.wav','.mp3','.svg'}:
        if Path(str(p)+'.import') not in tracked:
            problems.append('missing sidecar '+str(p))
    if p.suffix in {'.gd','.gdshader','.tscn','.tres','.gdshaderinc'}:
        text=p.read_text()
        for ref in re.findall(r'(?:\b(?:preload|load)\(|\bpath=|#include\s+)"([^"]+)"',text):
            references+=1
            try:
                check_ref(ROOT,p,ref,tracked,uid)
            except (OSError, RuntimeError, ValueError) as exc:
                problems.append(f'{p} -> {ref} ({exc})')
    if p.suffix=='.import':
        text=p.read_text()
        for dest in re.findall(r'(?m)^path(?:\.[^=]+)?="res://([^"]+)"',text):
            if not local(ROOT,Path(dest)).is_file(): problems.append('missing import '+dest)
        if 'importer="texture"' in text:
            maps['textures']+=1
            for key in ('mipmaps/generate=true','path.astc','path.etc2','path.bptc','path.s3tc','compress/normal_map=1'):
                maps[key]+=int(key in text)
# The two source MP3s have no clearance. The exporter must also exclude
# their remapped payloads. Only the reviewed effects may pass as new audio.
effects = {}
for line in Path(__file__).with_name('sfx.sha256').read_text().splitlines():
    digest, name = line.split(maxsplit=1)
    effects[Path(name)] = digest
credits = json.loads(Path('assets/environment_sfx/credits.json').read_text())
covered = set()
for source, record in credits.items():
    if not record.get('author') or record.get('license') not in {
        'https://creativecommons.org/licenses/by/3.0/', 'https://creativecommons.org/publicdomain/zero/1.0/'
    }:
        problems.append('review SFX license '+source)
    covered.update(record['outputs'])
excluded = {'assets/second-sky.mp3','assets/sauna-loop.mp3'}
for p in inputs:
    if p.suffix.lower() in ('.ogg','.wav','.mp3','.flac') and str(p) not in excluded and p not in effects:
        problems.append('unreviewed audio '+str(p))
for p, digest in effects.items():
    if p not in tracked or not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest()!=digest:
        problems.append('missing or changed effect '+str(p))
    if p.parent.name=='environment_sfx' and p.name not in covered:
        problems.append('missing attribution '+str(p))
    if p.parent.as_posix()=='native/life/encounters':
        notice=p.with_name('ASSETS.md')
        if notice not in tracked or digest not in notice.read_text() or 'CC0 1.0' not in notice.read_text():
            problems.append('missing encounter attribution '+str(p))
report = dict(effects=len(effects), excluded_audio=sorted(excluded),sha=sp.check_output(['git','rev-parse','HEAD'],text=True).strip(),
              source_bytes=sum(p.stat().st_size for p in tracked if p.exists()),
              assets_bytes=sum(p.stat().st_size for p in inputs if p.parts[0]=='assets' and p.exists()),
              types=types, texture_settings=maps, references=references, ids=len(uid),
              credits=sorted(str(p) for p in inputs if p.suffix in ('.md','.txt','.json')),
              issues=problems)
out=ROOT/'build/qa'
out.mkdir(exist_ok=True,parents=True)
(out/'resources.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
print(types,maps,'references',references,'uids',len(uid),'issues',len(problems))
for issue in problems[:30]: print(issue)
if not problems: print('PASS resource and sound manifest')
raise SystemExit(int(bool(problems)))
