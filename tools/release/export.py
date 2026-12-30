"""Invoke one preset with a private editor profile and the verified template directory."""
import argparse
import json
import os
from pathlib import Path
import sys
import tempfile
from gate import ROOT, engine_version, isolated, run

parser = argparse.ArgumentParser()
parser.add_argument('preset', choices=['iOS','Linux','Windows','macOS'])
parser.add_argument('destination', type=Path)
parser.add_argument('templates', type=Path)
args = parser.parse_args()
editor = os.getenv('GODOT','godot')
version = engine_version(editor)
out = ROOT/'build/qa'
out.mkdir(exist_ok=True, parents=True)
with tempfile.TemporaryDirectory() as home:
    prefix = 'Library/Application Support/Godot' if sys.platform=='darwin' else 'godot'
    mount = Path(home)/prefix/'export_templates/4.7.2.stable'
    mount.parent.mkdir(parents=True)
    mount.symlink_to(args.templates.resolve(strict=True),target_is_directory=True)
    cmd = [editor,'--headless','--export-release',args.preset,str(args.destination.resolve())]
    marker = '[ DONE ] '+('savepack' if args.preset in ('Linux','Windows') else 'export')
    log = out/('export-'+args.preset+'.log')
    result = run(cmd,log,isolated(home),900,marker)
    result['engine'] = version
    log.with_suffix('.json').write_text(json.dumps(result,indent=2)+'\n')
    print(args.preset,result['status'],result['exit'],result['diagnostic'])
    if result['status']!='pass':
        raise SystemExit(1)
    if args.preset=='Linux':
        with args.destination.open('rb') as f:
            header=f.read(20)
            if header[:6]!=b'\x7fELF\x02\x01' or header[18:20]!=b'\x3e\x00':
                raise ValueError('expected x86_64 ELF')
    if args.preset=='Windows':
        with args.destination.open('rb') as f:
            if f.read(2)!=b'MZ': raise ValueError('missing DOS header')
            f.seek(60)
            f.seek(int.from_bytes(f.read(4),'little'))
            if f.read(6)!=b'PE\0\0\x64\x86': raise ValueError('expected AMD64 PE')
