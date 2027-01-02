"""Disposable Linux integration view with *both* originals and imports absent.

Uses links for unrelated read-only resources. Never import or export this view.
It is a dependency proof, not an iOS build or an estimate of IPA size.
"""
import json
from pathlib import Path
import subprocess


def stripped(root, directory, dest, corridors=False, cities=False):
    inputs = json.loads((directory/'inputs.json').read_text())
    sources = {row['source'].removeprefix('res://') for pack in inputs.values() for row in pack['inputs'].values()}
    if len(sources) != (36 if cities else (19 if corridors else 4)) or not all(x.startswith('assets/') and '..' not in x for x in sources):
        raise ValueError('unexpected asset plan')
    omit = set(sources)
    for src in sources:
        sidecar = src+'.import'
        omit.add(sidecar)
        files = next(line for line in (root/sidecar).read_text().splitlines() if line.startswith('dest_files='))
        for name in json.loads(files.split('=',1)[1]):
            omit.add(name.removeprefix('res://'))
    tracked = subprocess.check_output(['git','ls-files','-z'],cwd=root,text=True).strip('\0').split('\0')
    imports = [x.relative_to(root).as_posix() for x in (root/'.godot/imported').iterdir() if not x.name.endswith('.md5')]
    dest.mkdir()
    for rel in tracked+imports+['.godot/global_script_class_cache.cfg','.godot/uid_cache.bin']:
        if rel in omit or rel.startswith(('.github/','docs/')):
            continue
        src = root/rel
        if src.is_file():
            path = dest/rel
            path.parent.mkdir(parents=True,exist_ok=True)
            path.symlink_to(src)
    if any((dest/x).exists() for x in omit):
        raise RuntimeError('bundled fallback still present')
    print('STRIPPED', len(sources), 'originals, sidecars and derivatives', len(omit))
    if cities:
        # Keep only the remaps authored by the base, with no downloaded metadata.
        for group in ("city_noctis", "city_aurelia", "city_xinhai"):
            for uri, row in inputs[group]["inputs"].items():
                sidecar = dest/(row["source"].removeprefix("res://")+".import")
                sidecar.parent.mkdir(parents=True, exist_ok=True)
                if sidecar.is_symlink() or not uri.startswith("res://media/"+group+"/"):
                    raise ValueError("unsafe remap")
                uid, = (line for line in (root/sidecar.relative_to(dest)).read_text().splitlines()
                        if line.startswith("uid="))
                sidecar.write_text('[remap]\nimporter="texture"\ntype="CompressedTexture2D"\n'
                                   +uid+'\npath="'+uri+'"\n')
    return dest
