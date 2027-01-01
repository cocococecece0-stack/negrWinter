"""Compare unedited Godot logs from wave9_slot5_profile.gd on matched cameras."""
import argparse
import json
import math
from pathlib import Path
from statistics import median


def quantiles(values):
    if not values:
        return None
    a = sorted(values)
    return dict(n=len(a), p50=median(a), p95=a[math.ceil(.95*len(a))-1],
                p99=a[math.ceil(.99*len(a))-1] if len(a) >= 100 else None, peak=a[-1])


def read(path):
    dataset = {}
    complete = False
    errors = []
    with path.open(encoding='utf-8') as trace:
        for line in trace:
            if any(msg in line for msg in ('ERROR:', 'SCRIPT ERROR', 'FAIL', 'leaked at exit')):
                errors.append(line.strip())
            if line.startswith('WAVE9_SLOT5_PROFILE_PASS'):
                complete = True
            if not line.startswith('S5 '):
                continue
            row = json.loads(line[3:])
            if 'stage' not in row:
                continue
            key = (row['stage'], row.get('hour'), row.get('weather'))
            if key in dataset:
                raise ValueError(f'duplicate {key} in {path}')
            dataset[key] = row
    if not complete or errors or len(dataset) <= 2:
        raise ValueError(f'incomplete run {path} {errors[:3]}')
    return dataset


def metrics(row):
    samples = row['samples_us']
    # First interval straddles the second warm-up. Keep its actual draw.
    result = {field: quantiles([v[i] for v in samples[int(i == 0):]])
              for i, field in enumerate(('interval_us', 'physics_us', 'director_window_us', 'sync_draw_us'))
              if i != 3 or 'calls' in row}
    for i, field in enumerate(('viewport_cpu_us', 'viewport_gpu_us')):
        values = [pair[i] for pair in row.get('viewport_us', [])[3:]]
        if values and min(values) > 0:
            result[field] = quantiles(values)
    for field in ('calls', 'prim', 'shadow_calls', 'shadow_prim', 'video_B', 'texture_B',
                  'VmRSS_KiB', 'VmHWM_KiB', 'field', 'warm_us', 'objects'):
        if field in row:
            result[field] = row[field]
    return result


def compare(before, after):
    a, b = read(before), read(after)
    if list(a) != list(b):
        raise ValueError('different order, weather or hours')
    out = []
    for key in a:
        x, y = a[key], b[key]
        if key[0] == 'start':
            if {k: v for k, v in x.items() if k != 'rev'} != {k: v for k, v in y.items() if k != 'rev'}:
                raise ValueError('different engine, device, renderer, rate, seed or viewport')
        elif key[0] == 'entry':
            if not all(r.get(k) for k in ('pressed','released','floor','cam') for r in (x,y)):
                raise ValueError('entry input gate failed')
        else:
            for field in ('eye', 'look', 'fov', 'sun', 'above', 'bank', 'wet'):
                if x[field] != y[field]:
                    raise ValueError(f'unmatched {field} at {key}')
            if any(len(x.get(f, [])) != len(y.get(f, [])) for f in ('samples_us','viewport_us')):
                raise ValueError('different sample count')
            x, y = metrics(x), metrics(y)
        out.append(dict(key=key, before=x, after=y))
    return out


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('before', type=Path)
    parser.add_argument('after', type=Path)
    args = parser.parse_args()
    print(json.dumps(compare(args.before, args.after), indent=2, ensure_ascii=False))
