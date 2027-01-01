"""Run after the official editor import. No importer sidecars are written."""
import argparse
from hashlib import md5, sha256
import json
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

import numpy as np
from fitting import BASE, Doc, HERE, ROOT, digest, joint_names, load, stats

def field(text,key):
    m=re.search('^'+key+'="([^"]+)"$',text,re.M)
    assert m,key
    return m[1]

def check_import(key,sha,other_uids):
    path=ROOT/key
    assert digest(path)==sha, key
    spec=Path(str(path)+'.import').read_text()
    uid=field(spec,"uid")
    assert field(spec,"source_file")=="res://"+key
    assert uid not in other_uids and uid.startswith('uid://'),(key,uid)
    other_uids.add(uid)
    files=json.loads(re.search(r'^dest_files=(\[.+\])$',spec,re.M)[1])
    # The editor hashes destinations in [deps] order, not by filename.
    to=md5()
    result={}
    for ref in files:
        assert ref.startswith("res://.godot/imported/")
        data=(ROOT/ref[6:]).read_bytes()
        to.update(data)
        result[ref]={"bytes":len(data),"sha256":sha256(data).hexdigest()}
    if key.endswith(".png"):
        assert "mipmaps/generate=true" in spec and "compress/high_quality=true" in spec
        assert {file.split('.')[-2] for file in files}=={'bptc','astc'},files
    cache=ROOT/'.godot/imported'/(path.name+'-'+md5(('res://'+key).encode()).hexdigest()+'.md5')
    text=cache.read_text()
    assert field(text,'source_md5')==md5(path.read_bytes()).hexdigest(),key
    assert field(text,'dest_md5')==to.hexdigest(),key
    return dict(uid=uid,source=sha,bytes=path.stat().st_size,artifacts=result)

def rig(d):
    inverse=[d.read(s['inverseBindMatrices']).tobytes() for s in d.g['skins']]
    channels=[(m.get('extras'),[[{k:d.read(v).tobytes() for k,v in t.items()} for t in p.get('targets',[])]
                               for p in m['primitives']]) for m in d.g['meshes']]
    return d.g['nodes'],d.g['skins'][0]['joints'],joint_names(d),inverse,channels

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--out',type=Path)
    args=ap.parse_args()
    before=HERE.parent/'cast7'
    fit=json.loads((HERE/'fit.json').read_text())
    all_glb=json.loads((before/'geometry.json').read_text())['outputs']
    inputs={k:v['sha256'] for k,v in all_glb.items()}
    for row in json.loads((before/'skin_sources.json').read_text())['textures'].values():
        for stem,d in row['outputs'].items():
            inputs['assets/characters/cast7/dermis/'+stem+'.png']=d
    atlas=json.loads((HERE/'groom.json').read_text())
    assert digest(ROOT/atlas['boot_tiles'])==atlas['boot_hash']
    inputs['assets/characters/cast8/groom.png']=atlas['output']
    assert fit['base']==BASE and len(inputs)==76 and len(fit['outputs'])==42
    uids=set()
    result={}
    with TemporaryDirectory() as td:
        for key,sha in inputs.items():
            row=check_import(key,sha,uids)
            if key in all_glb:
                path=Path(key)
                original,old=load(BASE,path,Path(td))
                candidate=Doc(ROOT/path)
                assert rig(original)==rig(candidate),key
                row.update(triangles=[stats(original),stats(candidate)],joints=len(joint_names(candidate)))
                if key in fit['outputs']:
                    info=fit['outputs'][key]
                    assert info['source']==old and info['sha256']==sha
                    assert info['triangles']==row['triangles'] and info['joints']==row['joints']
                else:
                    assert old==sha
            result[key]=row
    # Narrow path check for changed production scripts. ResourceLoader
    # also resolves dynamic catalog entries in the boot and wardrobe tests.
    paths=set()
    files=subprocess.check_output(['git','diff','--name-only',BASE,'--','native/human_v3','assets/skins/v4'],cwd=ROOT,text=True)
    for name in files.splitlines():
        if not name.endswith(('.gd','.gdshader')):continue
        for ref in re.findall(r'"(res://[^"]+\.(?:gd|tres|glb|tscn|png|jpg|gdshader))"',(ROOT/name).read_text()):
            assert (ROOT/ref[6:]).is_file(),(name,ref)
            paths.add(ref)
    print("CAST8_IMPORT_PASS sources",len(result),"unique_uids",len(uids),"artifacts",sum(len(r['artifacts']) for r in result.values()),
          "literal_files",len(paths),"rigs",len(all_glb),"inverse_binds and morphs unchanged")
    if args.out:
        assert ROOT not in args.out.resolve().parents
        args.out.write_text(json.dumps(result,sort_keys=True,indent=2)+'\n')

if __name__=='__main__':main()
