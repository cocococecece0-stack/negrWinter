"""Pair warm frame samples by capture ID. No comparison across renderers.
Run python3 tools/morozov_winter/compare.py BASE_LOG HEAD_LOG OUTPUT_MD
"""
from pathlib import Path
import re
import sys

def read(path):
    log = path.read_text()
    if any(e in log for e in ['ERROR:', 'SHADER ERROR', 'SCRIPT ERROR', 'Assertion failed']):
        raise ValueError('Invalid capture '+str(path))
    header = re.search(r'^PROFILE (.+) n=(\d+)$', log, re.M)
    if not header or int(header[2])<20:
        raise ValueError('Insufficient samples')
    shots = {}
    for line in log.splitlines():
        m = re.match(r'^(\S+) (\(\d+, \d+\)) draws=', line)
        if not m: continue
        values = {k:float(v) for k,v in re.findall(r'(\w+)=([0-9.]+)',line)}
        assert m[1] not in shots and values['draws']>0 and values['prim']>0
        shots[m[1]] = m[2],values
    return header[0], shots

def pair(before, after, output):
    info,a = read(before)
    same,b = read(after)
    if info!=same or list(a)!=list(b) or not a:
        raise ValueError('Different driver, profile, view order or count')
    columns = [('draws',0),('prim',0),('shadow',0),('video_MiB',1),('median_ms',1),('p95_ms',1)]
    rows = [f'# {info}', '', 'База 41902a8 → версия PR 59. Разрешение '+next(iter(a.values()))[0]+'.',
            '', '| Камера | Вызовы | Примитивы | Теневые | Видео, МиБ | Медиана, мс | p95, мс |',
            '|---|---:|---:|---:|---:|---:|---:|']
    for name,(size,left) in a.items():
        assert size==b[name][0]
        right = b[name][1]
        cells = [f'{left[key]:.{n}f} → {right[key]:.{n}f}' for key,n in columns]
        rows.append('| '+name+' | '+' | '.join(cells)+' |')
    output.write_text('\n'.join(rows)+'\n')

if __name__ == '__main__':
    pair(*map(Path,sys.argv[1:]))
