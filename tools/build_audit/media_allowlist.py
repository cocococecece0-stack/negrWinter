"""Detached, read-only dry run for the reviewed PR124 cue inventory.

No installer, URL, signing, PCK, archive or implicit globs as delivery inputs.
Only exact SHA-pinned raw Vorbis leaves. No transitive ResourceLoader imports.
"""
import csv
import hashlib
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'docs/handoff/cinematics_v2/AUDIO_MANIFEST.csv'
REGISTRY = ROOT / 'docs/handoff/wave4/boot-audio/03-sfx.patch'
BANK = ROOT / 'assets/audio/cinematics_v2'


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def validate(row, reviewed):
    name = row['file']
    require(re.fullmatch('[a-z0-9_]+[.]ogg', name), 'invalid leaf name')
    path = BANK / name
    require(path.is_file() and path.resolve() == path, 'missing file or alias')
    require(row['license'] == 'CC0-1.0' and row['origin'].startswith('negrWinter'), 'rights')
    require(0 < path.stat().st_size <= 16*1024**2, 'size')
    with path.open('rb') as f:
        digest = hashlib.file_digest(f, 'sha256').hexdigest()
    require(digest == row['sha256'] == reviewed.get(name), 'hash or unreviewed cue')
    meta = json.loads(subprocess.check_output([
        'ffprobe','-v','error','-show_entries','stream=codec_name,sample_rate,channels,duration:format=format_name',
        '-of','json',str(path)]))
    require(meta['format']['format_name']=='ogg' and len(meta['streams'])==1, 'container')
    audio = meta['streams'][0]
    require(audio['codec_name']=='vorbis' and audio['channels'] in (1,2), 'codec')
    require(int(audio['sample_rate'])==int(row['hz']), 'rate')
    require(abs(float(audio['duration'])*int(row['hz'])-int(row['samples']))<=2, 'samples')
    return path.stat().st_size, audio['channels']


if __name__ == '__main__':
    reviewed = {n:d for d,n in re.findall(r'^\+([0-9a-f]{64})  assets/audio/cinematics_v2/([a-z0-9_]+\.ogg)$',
                                         REGISTRY.read_text(), re.M)}
    with SOURCE.open() as f:
        rows = list(csv.DictReader(f))
    require(len(reviewed)==len(rows)==48 and {r['file'] for r in rows}==set(reviewed), 'registry')
    require({p.name for p in BANK.iterdir() if not p.name.endswith('.ogg.import')}==set(reviewed), 'stray asset')
    for bad in ('../tide.cfg','voice.ogg.gd','uid://fake','addon.pck','../core.gd','sfx.tres','sfx.ogg?token'):
        try:
            validate(dict(rows[0],file=bad), reviewed)
        except ValueError:
            continue
        raise RuntimeError('accepted invalid path')
    measured = [validate(row,reviewed) for row in rows]
    print(json.dumps(dict(dry_run=True, published=False, approved=len(measured), mono=sum(ch==1 for _,ch in measured),
                          source_bytes=sum(size for size,_ in measured), largest=max(size for size,_ in measured),
                          archives=0, code=0, dependencies=0, rejected=7)))
