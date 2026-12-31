"""Dry-run inventory only. No engine invocation, export, remote access or pack creation."""
from pathlib import Path
import argparse, collections, csv, hashlib, json, re, subprocess, zipfile
from PIL import Image
from collections import defaultdict, Counter

ROOT=Path(__file__).resolve().parents[2]
SCRIPT={'.tscn','.gd','.tres','.gdshader','.gdshaderinc'}
REF=re.compile(r'(\bpreload\(|\bload\(|\bpath\s*=\s*|#include\s+)"([^"]+)"')
IMAGE={'.webp','.png','.jpg','.hdr','.svg'}
SOUND={'.wav','.ogg','.mp3','.flac'}
MODEL={'.glb','.obj','.gltf','.bin'}
SKIP={'assets/second-sky.mp3','assets/sauna-loop.mp3'}
ROUTES={'city_morozov':('morozov','north/','snow_02'), 'city_xinhai':('xinhai','canal/'),
        'city_aurelia':('aurelia',), 'city_noctis':('noctis',),'corridors':('country/',),'atlas':('atlas/',)}

def bucket(name):
    if name.startswith(('native/core/boot/', 'platform/ios_launch/')): return 'bootstrap'
    if name in SKIP: return 'excluded'
    if name.startswith('assets/audio/cinematics_v2/'): return 'audio_extra'
    if name.endswith(('/pc.glb','_pc.glb')) or '/pc/' in name: return 'pc_ultra'
    return next((label for label,tags in ROUTES.items() if any(tag in name for tag in tags)), 'core_shared')

def category(ext):
    return 'image' if ext in IMAGE else 'audio' if ext in SOUND else 'mesh' if ext in MODEL else 'video' if ext in ('.mp4','.ogv') else 'code' if ext in SCRIPT else 'other'

def output(path,rows):
    with path.open('w',newline='') as f:
        if rows:
            w=csv.DictWriter(f,fieldnames=rows[0],lineterminator='\n')
            w.writeheader()
            w.writerows(rows)

def sha256(f):
    with f.open('rb') as stream:
        return hashlib.file_digest(stream,'sha256').hexdigest()

def run():
    ap=argparse.ArgumentParser()
    ap.add_argument('project',type=Path,help='full imported source tree, no export required')
    ap.add_argument('out',type=Path)
    ap.add_argument('--existing',type=Path,help='optional owner-authorized local artifact, metadata only')
    args=ap.parse_args()
    out=args.out
    out.mkdir(parents=True,exist_ok=True)
    pro=args.project.resolve()
    def git(*flags):
        return subprocess.check_output(['git',*flags],cwd=ROOT,text=True).strip()
    files=set(git('ls-files','--','native','platform','assets').splitlines())
    def source(name):
        p=ROOT/name
        if not p.is_file(): p=pro/name
        if not p.resolve().is_relative_to(ROOT) and not p.resolve().is_relative_to(pro): raise ValueError('outside project')
        return p
    issues=[]
    uids={}
    for name in sorted(files):
        f=source(name)
        if not f.is_file(): issues.append('missing '+name); continue
        if f.suffix in ['.import','.uid']:
            for uid in re.findall(r'^(?:uid=")?(uid://\w+)',f.read_text(),re.M):
                if uid in uids: issues.append('duplicate '+uid)
                uids[uid]=name.removesuffix(f.suffix)
    eager=defaultdict(set)
    refs=Counter()
    lazy=[]
    rows=[]
    hashes=defaultdict(list)
    caps=Counter()
    for name in sorted(files):
        f=source(name)
        if not f.is_file() or f.suffix in ['.uid','.import']: continue
        if f.suffix in SCRIPT:
            text=f.read_text()
            for tag,ref in REF.findall(text):
                if ref.startswith('user://'): continue
                if ref.startswith('uid://'):
                    refs['uid']+=1
                    if ref not in uids: issues.append('unknown '+ref);continue
                    dst=uids[ref]
                else:
                    rel=Path(ref[6:]) if ref.startswith('res://') else Path(name).parent/ref
                    if '..' in rel.parts: refs['parent']+=1
                    resolved=(ROOT/rel).resolve()
                    if not resolved.is_relative_to(ROOT): issues.append('escape '+ref);continue
                    dst=resolved.relative_to(ROOT).as_posix()
                targets=[dst]
                if dst=='assets/pbr_refinement/ashlar_':
                    targets=[dst+n+'_1k.jpg' for n in ('diff','nor_gl')]
                elif dst=='assets/%s.glb' and name=='native/aurelia_street.gd':
                    targets=['assets/'+x+'.glb' for x in ['aurelia_art/bistro','scans/painted_wooden_bench','scans/metal_trash_can','scans/fire_hydrant']]
                elif ref.endswith('_'):
                    suffixes=('arm.jpg','diff.jpg','nor_gl.jpg') if dst.endswith(('snow_02_','river_')) else (('arm.png','diff.png','nor_gl.png') if dst.endswith('fixtures_') else ('mobile.glb','pc.glb','mobile_far.glb'))
                    targets=[dst+s for s in suffixes]
                elif '%' in ref or ref.endswith('/'):
                    pat=re.escape(dst).replace('%s','[^/]+').replace('%d','[0-9]+')
                    if ref.endswith('/'): pat+='/.*'
                    targets=sorted(t for t in files if re.fullmatch(pat,t) and not t.endswith(('.import','.uid')))
                    refs['families']+=1
                    if not targets: issues.append(name+' empty '+ref)
                for d in targets:
                    if d not in files: issues.append(name+' missing '+d);continue
                    kind='lazy' if tag=='load(' else 'eager'
                    refs[kind]+=1
                    if kind=='eager': eager[name].add(d)
                    elif name.startswith('native/core/boot/'): lazy.append([name,d])
        src=f.stat().st_size
        sha=sha256(f)
        hashes[sha].append(name)
        sizes={}
        flags=[]
        params=''
        if name+'.import' in files:
            params=source(name+'.import').read_text()
            for fmt,path in re.findall(r'^path(?:\.(\w+))?="res://([^"]+)"',params,re.M):
                dest=(pro/path).resolve()
                if not dest.is_relative_to((pro/'.godot/imported').resolve()) or not dest.is_file():
                    issues.append('missing import '+path)
                else: sizes[fmt or 'all']=dest.stat().st_size
            if f.suffix in IMAGE:
                for flag in ['compress/high_quality=true','compress/normal_map=1','mipmaps/generate=true','path.astc','path.etc2','path.bptc','path.s3tc']:
                    if flag in params: caps[flag]+=1
                if 'mipmaps/generate=true' not in params: flags.append('check-mips')
                if ('_nor_' in name or '_normal' in name) and 'compress/normal_map=1' not in params: flags.append('check-normal')
                if '_ao' in name or '_arm' in name or '_orm' in name: flags.append('channels')
        dims=''
        if f.suffix in {'.png','.webp','.jpg'}:
            with Image.open(f) as im:
                dims='%dx%d'%im.size
                if max(im.size)>=4096: flags.append('4K')
        if f.suffix in ('.wav','.mp4','.mp3'): flags.append('media')
        pack=bucket(name)
        def chosen(formats):
            return next((sizes[k] for k in formats if k in sizes),0)
        ios=chosen(['astc','etc2','all'])
        pc=chosen(['bptc','s3tc','all'])
        rows.append(dict(path=name,group=pack,category=category(f.suffix),source=src,cache=sum(sizes.values()),ios=ios,pc=pc,
                         formats=' '.join(sizes),dimensions=dims,review=' '.join(flags),sha256=sha))
    def closure(start):
        pending=list(start)
        seen=set()
        while pending:
            item=pending.pop()
            if item in seen:continue
            seen.add(item)
            pending.extend(eager[item])
        return sorted(seen)
    roots={}
    for root in ['native/core/boot/BootShell.tscn','native/main.tscn','native/morozov_destructible_demo.tscn']:
        chain=closure([root]+(['platform/ios_launch/compass-768.png'] if root.endswith('BootShell.tscn') else []))
        roots[root]=dict(files=len(chain),source=sum(source(t).stat().st_size for t in chain),media=[t for t in chain if t.startswith('assets/')])
        if root.endswith('BootShell.tscn') and (roots[root]['media'] or roots[root]['source']>=500000): issues.append('shell closure')
    output(out/'assets.csv',rows)
    output(out/'top50.csv',sorted(rows,key=lambda r:r['cache'] or r['source'],reverse=True)[:50])
    totals=defaultdict(Counter)
    for r in rows:
        for key in ('source','cache','ios','pc'): totals[r['group']][key]+=r[key]
    extra=None
    if args.existing:
        a=args.existing
        extra=dict(length=a.stat().st_size,sha256=sha256(a))
        if zipfile.is_zipfile(a):
            with zipfile.ZipFile(a) as z: extra['uncompressed_members']=sum(i.file_size for i in z.infolist())
    summary=dict(revision=git('rev-parse','HEAD'),dry_run=True,artifact=extra,roots=roots,boot_lazy=lazy,problems=issues,refs=refs,
                 uids=len(uids),textures=caps,buckets=totals,duplicates={k:v for k,v in hashes.items() if len(v)>1},
                 totals={k:sum(r[k] for r in rows) for k in ('source','cache','ios','pc')},
                 notes='Source + alternative import inventory. Zero means no matching imported data. No PCK, installed size, VRAM or network bytes inferred.')
    (out/'inventory.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n')
    print(summary['totals'],refs,len(issues),issues[:6])
    if issues:raise SystemExit(1)

if __name__=='__main__':run()
