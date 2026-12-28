"""Restore verified CC0 source files outside the Godot project."""
import argparse
import hashlib
import json
from pathlib import Path
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'assets' / 'xinhai_world'
SOURCES = json.loads((ART / 'SOURCES.json').read_text())['assets']


def restore(target, name):
    for leaf, record in SOURCES[name]['files'].items():
        path = (target / name / leaf).resolve()
        if not path.is_relative_to(target.resolve()):
            raise ValueError(leaf)
        url = record['url']
        if not url.startswith('https://dl.polyhaven.org/file/ph-assets/'):
            raise ValueError(url)
        if path.exists():
            if hashlib.sha256(path.read_bytes()).hexdigest() != record['sha256']:
                raise ValueError(f'Existing source differs, preserving {path}')
            continue
        req = Request(url, headers={'User-Agent': 'negrWinter-art/1.0 (https://github.com/cocococecece0-stack/negrWinter)'})
        with urlopen(req, timeout=90) as stream:
            data = stream.read(32 << 20)
        if hashlib.sha256(data).hexdigest() != record['sha256']:
            raise ValueError(f'Changed download at {url}')
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_bytes(data)
    print('CC0 verified', name)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('target', type=Path)
    args = parser.parse_args()
    if args.target.resolve().is_relative_to(ROOT):
        parser.error('keep downloads outside the game checkout')
    for asset in SOURCES:
        restore(args.target, asset)
