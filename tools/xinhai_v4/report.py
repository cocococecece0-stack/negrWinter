"""Validate paired Xinhai runs and write one row per view with raw counters."""
import argparse
import csv
import json
from pathlib import Path
from statistics import mean, median
import sys


def read(log):
    lines = log.read_text().splitlines()
    for line in lines:
        if any(tag in line for tag in ('ERROR:', 'ObjectDB instances leaked', 'resources still in use')):
            raise ValueError(f'{log} failed: {line}')
    source, = [line.split()[1] for line in lines if line.startswith('SOURCE ')]
    settings, = [json.loads(line[11:]) for line in lines if line.startswith('XH_CONTEXT ')]
    rows = [json.loads(line[9:]) for line in lines if line.startswith('XH_FRAME ')]
    if len(rows) != 20 or len({r['view'] for r in rows}) != 20 or 'PASS: Xinhai counters 20' not in lines:
        raise ValueError(f'Incomplete or duplicate views in {log}')
    return source, settings, rows


def compare(before, after):
    old, profile, left = read(before)
    new, config, right = read(after)
    if old == new or profile != config:
        raise ValueError(f'Invalid pair: {old} / {new}, {profile} / {config}')
    fields = ('view', 'eye', 'target', 'weather')
    for a, b in zip(left, right, strict=True):
        if any(a[k] != b[k] for k in fields):
            raise ValueError(f'Unmatched views: {a} / {b}')
        row = {**profile, **{k: a[k] for k in fields}}
        for label, sha, r in [('before', old, a), ('after', new, b)]:
            if len(r['frame_us']) != profile['count'] or min(r['frame_us']) <= 0 or r['draws'] <= 0:
                raise ValueError(f'Invalid counters for {r["view"]}')
            row['revision_'+label] = sha
            for key in ('draws', 'shadow_draws', 'primitives', 'shadow_primitives',
                        'video_bytes', 'texture_bytes', 'buffer_bytes'):
                row[key+'_'+label] = r[key]
            row['frame_us_'+label] = json.dumps(r['frame_us'])
        yield row
    for rev, rows in [(old, left), (new, right)]:
        print(profile['renderer'], rev[:10],
              'mean visible', mean(r['draws'] for r in rows),
              'peak visible', max(r['draws'] for r in rows),
              'mean shadow', mean(r['shadow_draws'] for r in rows),
              'mean primitives', mean(r['primitives'] for r in rows),
              'max MiB', round(max(r['video_bytes'] for r in rows)/2**20, 2),
              'max texture MiB', round(max(r['texture_bytes'] for r in rows)/2**20, 2),
              'median of medians ms', round(median(median(r['frame_us']) for r in rows)/1000, 2),
              file=sys.stderr)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('logs', type=Path, nargs='+', help='base.log v4.log pairs')
    args = parser.parse_args()
    records = [row for pair in zip(args.logs[::2], args.logs[1::2], strict=True) for row in compare(*pair)]
    out = csv.DictWriter(sys.stdout, fieldnames=records[0], lineterminator='\n')
    out.writeheader()
    out.writerows(records)
