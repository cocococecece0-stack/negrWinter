"""Fetch the pinned Poly Haven glTF dependencies and pack 4 x 496 px per sheet."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[2]
cache = Path(sys.argv[1])
out = root / 'assets/streetside'
manifest = out / 'SOURCES.json'
registry = json.loads(manifest.read_text()) if manifest.exists() else {}
groups = json.loads(Path(__file__).with_name('library.json').read_text())

def get(path, url, digest=None):
    path.parent.mkdir(parents=True, exist_ok=True)
    if not path.exists():
        subprocess.run(['curl', '-fsSL', '--retry', '2', url, '-o', path], check=True)
    if digest and hashlib.md5(path.read_bytes()).hexdigest() != digest:
        raise ValueError(path)
    return path

for group, ids in groups.items():
    for key in ids:
        folder = cache / key
        api = get(folder/'api.json', 'https://api.polyhaven.com/files/'+key)
        asset = json.loads(api.read_text())['gltf']['1k']['gltf']
        files = {key+'.gltf': asset, **asset['include']}
        record = dict(page='https://polyhaven.com/a/'+key, license='https://polyhaven.com/license',
                      spdx='CC0-1.0', sheet=group, slot=ids.index(key), sha256={})
        for name, meta in files.items():
            path = get(folder/name, meta['url'], meta['md5'])
            record['sha256'][name] = hashlib.sha256(path.read_bytes()).hexdigest()
        if key in registry and registry[key]!=record:
            raise ValueError('Source changed: '+key)
        registry[key] = record
    for channel in ['diff','nor_gl','arm']:
        # Extrude each tile by 8 texels. Resample data maps in encoded numeric space.
        parts = []
        for key in ids:
            src = cache/key/'textures'/f'{key}_{channel}_1k.jpg'
            parts += ['(',src,'-filter','Lanczos','-resize','496x496!',
                      '-virtual-pixel','edge','-set','option:distort:viewport','512x512-8-8',
                      '-distort','SRT','0','+repage',')']
        subprocess.run(['magick','(',*parts[:len(parts)//2],'+append',')','(',*parts[len(parts)//2:],'+append',')',
                        '-append','-sampling-factor','4:4:4','-quality','92','-strip',
                        out/f'{group}_{channel}.jpg'],check=True)
manifest.write_text(json.dumps(registry,indent=2)+'\n')
