"""Read tracked inputs and imported destinations without mutating UIDs."""
from pathlib import Path
import collections
import json
import os
import re
import subprocess as sp
from gate import ROOT

os.chdir(ROOT)
tracked = {Path(f) for f in sp.check_output(['git','ls-files','-z'],text=True).split('\0') if f}
inputs = [p for p in tracked if p.parts[0] in ('assets','native')]
problems = []
uid = {}
types = collections.Counter()
maps = collections.Counter()
references = 0
for p in sorted(inputs):
    types[p.suffix]+=1
    if not p.is_file():
        problems.append(str(p))
        continue
    with p.open('rb') as f:
        if f.read(128).startswith(b'version https://git-lfs.github.com/spec/v1'):
            problems.append('unfetched LFS '+str(p))
    if p.suffix in {'.jpg','.png','.glb','.obj','.webp','.gltf','.hdr','.ogg','.mp3','.svg'}:
        if Path(str(p)+'.import') not in tracked:
            problems.append('missing sidecar '+str(p))
    if p.suffix in {'.gd','.gdshader','.tscn','.tres','.gdshaderinc'}:
        text=p.read_text()
        for ref in re.findall(r'(?:\b(?:preload|load)\(|\bpath=|#include\s+)"([^"]+)"',text):
            if ref.startswith(('user://','uid://')) or '%' in ref or ref.endswith('/'): continue
            target=Path(ref[6:]) if ref.startswith('res://') else p.parent/ref
            references+=1
            if ref.endswith('_'):
                suffixes = ('arm.jpg','diff.jpg','nor_gl.jpg') if ref.endswith('/river_') else (
                    ('arm.png','diff.png','nor_gl.png') if ref.endswith('/fixtures_') else
                    ('mobile.glb','mobile_far.glb','pc.glb'))
                for suffix in suffixes:
                    if Path(str(target)+suffix) not in tracked: problems.append(str(p)+' -> '+ref+suffix)
            elif target not in tracked: problems.append(str(p)+' -> '+ref)
    if p.suffix in {'.import','.uid'}:
        text=p.read_text()
        if Path(str(p).removesuffix(p.suffix)) not in tracked:
            problems.append('orphan '+str(p))
        for value in re.findall(r'(?m)^(?:uid=")?(uid://[a-z0-9]+)',text):
            if value in uid: problems.append('duplicate UID '+str(p)+' '+uid[value])
            uid[value]=str(p)
        if p.suffix=='.import':
            for dest in re.findall(r'(?m)^path(?:\.[^=]+)?="res://([^"]+)"',text):
                if not Path(dest).is_file(): problems.append('missing import '+dest)
            if 'importer="texture"' in text:
                maps['textures']+=1
                for key in ('mipmaps/generate=true','path.astc','path.etc2','path.bptc','path.s3tc','compress/normal_map=1'):
                    maps[key]+=int(key in text)
report = dict(sha=sp.check_output(['git','rev-parse','HEAD'],text=True).strip(),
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
raise SystemExit(int(bool(problems)))
