"""Read-only scan of imported, NOT exported, project. Never add the two renderer variants together."""
import argparse
import csv
import json
import re
import struct
from collections import Counter
from pathlib import Path

ap = argparse.ArgumentParser()
ap.add_argument("root",type=Path)
ap.add_argument("out",type=Path)
args=ap.parse_args()
root=args.root.resolve()
args.out.mkdir(parents=True,exist_ok=True)
rows=[]
formats=Counter()
for side in sorted((root/'assets').rglob('*.import')):
    path=side.with_suffix('')
    if not path.is_file(): continue
    text=side.read_text()
    match=re.search(r'^path(?:\.(astc|etc2))?="res://([^"]+)"',text,re.M)
    if not match: continue
    kind = re.search(r'^importer="(.+?)"',text,re.M).group(1)
    fmt=match.group(1) or 'shared'
    blob=root/match.group(2)
    size=blob.stat().st_size if blob.is_file() else -1
    formats[fmt]+=1
    mips='mipmaps/generate=true' in text
    w=h=estimate=0
    if blob.is_file() and blob.suffix=='.ctex':
        with blob.open('rb') as f: header=f.read(52)
        if header[:4]==b'GST2':
            w,h=struct.unpack_from('<II',header,8)
            if fmt in ('astc','etc2'):
                estimate=max(0,size-52)
            else:
                # RGBA8 planning estimate only. HDR, masks and source packing vary.
                estimate=int(w*h*(8 if path.suffix=='.hdr' else 4)*(4/3 if mips else 1))
    if blob.suffix=='.ctexarray' and fmt!='shared': estimate=size
    flags=[]
    if size<0: flags.append('missing import')
    if w>=2048 or h>=2048: flags.append('check tier')
    if w>=512 and not mips: flags.append('review no mips (except UI/data)')
    if w>=1024 and fmt=='shared': flags.append('review mobile format')
    rows.append(dict(path=str(path.relative_to(root)),category=kind,source=path.stat().st_size,
                     imported=size,format=fmt,width=w,height=h,mips=int(mips),texture_est=estimate,
                     review=' / '.join(flags)))
for f in sorted((root/'native').rglob('*')):
    if f.suffix in ('.gdshader','.tscn'):
        rows.append(dict(path=str(f.relative_to(root)),category=f.suffix,source=f.stat().st_size,
                         imported=0,format='source',width=0,height=0,mips=0,texture_est=0,review=''))
def save(name, items):
    with (args.out/(name+'.csv')).open('w') as f:
        wr=csv.DictWriter(f,fieldnames=rows[0].keys(),lineterminator='\n')
        wr.writeheader()
        wr.writerows(items)
for k in ('imported','source','texture_est'):
    save('top20_'+k, sorted(rows,key=lambda x:-x[k])[:20])
save('review',[r for r in rows if r['review']])
save('by_type',[r for k in sorted(set(x['category'] for x in rows))
                for r in sorted((x for x in rows if x['category']==k),key=lambda x:-max(x['imported'],x['source']))[:5]])
def deps(start):
    todo=[start]
    seen=set()
    while todo:
        p=todo.pop()
        if p in seen: continue
        seen.add(p)
        if p.suffix not in ('.gd','.tscn','.tres','.gdshader','.gdshaderinc'): continue
        names=re.findall(r'(?:preload\(\s*|\bpath=|#include\s+)"([^"]+)"',p.read_text())
        if p.name=='shell.gd': names.append('res://platform/ios_launch/compass-768.png')
        for target in names:
            file=root/target[6:] if target.startswith('res://') else p.parent/target
            if file.is_file(): todo.append(file.resolve())
            elif str(file).startswith(str(root/'native/core/boot')): raise FileNotFoundError(file)
    return {str(p.relative_to(root)):p.stat().st_size for p in sorted(seen)}
shell=deps(root/'native/core/boot/BootShell.tscn')
world=deps(root/'native/main.tscn')
assert sum(shell.values())<500000 and 'native/main.tscn' not in shell
report=dict(formats=formats,missing=[x['path'] for x in rows if x['imported']<0],
            shell=shell,shell_bytes=sum(shell.values()),main_files=len(world),main_bytes=sum(world.values()),
            main_top=sorted(world.items(),key=lambda it:-it[1])[:12])
(args.out/'graph.json').write_text(json.dumps(report,indent=2)+'\n')
print(report)
assert not report['missing']
